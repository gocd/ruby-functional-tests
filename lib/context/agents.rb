##########################################################################
# Copyright 2022 Thoughtworks, Inc.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
##########################################################################
module Context
  class Agents
    include FileUtils
    include Singleton

    START_COMMAND = OS.windows? ? %w[cmd /c start-go-agent-service.bat] : 'bin/go-agent'
    STOP_COMMAND = OS.windows? ? %w[cmd /c stop-go-agent-service.bat] : 'bin/go-agent'
    attr_accessor :agent_wrk_dirs

    def initialize
      @agent_wrk_dirs = []
    end

    def start_an_agent_in(dir)
      rm_rf(dir)
      mkdir_p dir
      cp_r "#{GoConstants::AGENT_DIR}/.", "#{dir}/"
      prepare_wrapper_conf(dir.to_s, GoConstants::AGENT_BOOTSTRAPPER_SYSTEM_PROPERTIES, GoConstants::AGENT_SYSTEM_PROPERTIES)
      Bundler.with_original_env do
        process = ChildProcess.build(START_COMMAND, 'start', '-serverUrl', "http://127.0.0.1:#{GoConstants::SERVER_PORT}/go")
        process.detach = true
        process.environment['GO_PIPELINE_COUNTER'] = GoConstants::GO_PIPELINE_COUNTER
        process.cwd = dir
        process.start
      end
    end

    def prepare_wrapper_conf(agent_loc, bootstrapper_properties, agent_properties)
      File.open("#{agent_loc}/wrapper-config/wrapper-properties.conf", 'w') do |file|
        # The wrapper starts the bootstrapper JVM with these...
        bootstrapper_properties.each_with_index{|item, index|
          file.puts("wrapper.java.additional.#{index.to_i + 100}=#{item}")
        }
        # ...whereas the agent runs in a separate JVM forked by the bootstrapper, which only receives AGENT_STARTUP_ARGS.
        # Append to (rather than replace) the defaults, via an intermediate set.default variable, since Tanuki duplicates
        # appended values when a variable references itself directly.
        file.puts("set.default.AGENT_STARTUP_ARGS_INTERNAL=%AGENT_STARTUP_ARGS% #{agent_properties.join(' ')}")
        file.puts('set.AGENT_STARTUP_ARGS=%AGENT_STARTUP_ARGS_INTERNAL%')
      end
    end

    def create_agents(count)
      (1..count.to_i).each do |n|
        create_agent(n)
      end
    end

    def create_stopjob(filename)
      agent_wrk_dirs.each { |agent_dir| FileUtils.touch "#{agent_dir}/#{filename}" }
    end

    def delete_stopjob(filename)
      agent_wrk_dirs.each { |agent_dir| File.delete("#{agent_dir}/#{filename}") if File.exist?("#{agent_dir}/#{filename}") }
    end

    def delete_stopjobs
      delete_stopjob("stopjob")
      delete_stopjob("failjob")
    end

    def destroy_agents(count)
      (1..count.to_i).each do |n|
        destroy_agent(n)
      end
      rm_rf(GoConstants::GAUGE_AGENT_DIR)
      @agent_wrk_dirs.clear
    end

    private

    def run_agent_on_docker(identifier)
      manifest = select_agent_image('target/docker-agent')
      oci_folder = "target/docker-agent/oci-#{manifest.image.gsub('.', '-')}"

      sh %(regctl image import ocidir://#{oci_folder}:#{manifest.tag} "target/docker-agent/#{manifest.file}")
      manifest.clean_artifacts
      sh %(regctl image export --name #{manifest.image}:#{manifest.tag} --platform local ocidir://#{oci_folder}:#{manifest.tag} "target/docker-agent/native-#{manifest.file}")
      sh %(rm -rf #{oci_folder})
      sh %(docker load < "target/docker-agent/native-#{manifest.file}")
      sh %(rm -rf target/docker-agent)

      sh %(docker rm --force --volumes agent_#{identifier} || true)
      find_server_docker_ip = "docker inspect gauge_server --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'"
      sh %(docker run -d \
        --name agent_#{identifier} \
        -v #{GoConstants::TEMP_DIR}:/materials \
        -e AGENT_BOOTSTRAPPER_JVM_ARGS='#{GoConstants::AGENT_BOOTSTRAPPER_SYSTEM_PROPERTIES.join(" ")}' \
        -e GOCD_AGENT_JVM_OPTS='#{GoConstants::AGENT_SYSTEM_PROPERTIES.join(" ")}' \
        -e GO_SERVER_URL=http://$(#{find_server_docker_ip}):#{GoConstants::SERVER_PORT}/go \
        -e AGENT_AUTO_REGISTER_KEY='functional-tests' \
        #{manifest.image =~ /dind/ ? '--privileged' : ''} \
        #{manifest.image}:#{manifest.tag})
    end

    def select_agent_image(folder)
      manifest = DockerManifestParser.new(folder)

      unless ENV['RUN_ON_ALL_SERVER_IMAGE'] || !ENV['GO_JOB_RUN_COUNT'] || manifest.has_image_count?(ENV['GO_JOB_RUN_COUNT'].to_i)
        raise "Expected job to be configured with GO_JOB_RUN_COUNT=#{manifest.image_count} (current=#{ENV['GO_JOB_RUN_COUNT']}) as manifest implies that's how many agent images we have to test on #{RUBY_PLATFORM}"
      end

      image_index = (ENV['GO_JOB_RUN_INDEX']&.to_i || 1) - 1
      manifest.select_image_info_at(image_index)
    end

    def create_agent(n)
      if GoConstants::RUN_ON_DOCKER
        run_agent_on_docker(n)
        return
      end
      agent_directory = "#{GoConstants::GAUGE_AGENT_DIR}/agent-#{n}"
      if File.exist?("#{agent_directory}/.agent-bootstrapper.running")
        destroy_agent(n)
      end
      start_an_agent_in agent_directory
      @agent_wrk_dirs << agent_directory
    end

    def destroy_agent(n)
      if GoConstants::RUN_ON_DOCKER
        sh %(docker rm --force --volumes agent_#{n} || true)
        return
      end
      Bundler.with_original_env do
        process = ChildProcess.build(STOP_COMMAND, 'stop')
        process.detach = true
        process.environment['PID_FILE'] = 'go-agent.pid'
        process.environment['MANUAL_SETTING'] = 'Y'
        process.environment['DAEMON'] = 'Y'
        process.cwd = "#{GoConstants::GAUGE_AGENT_DIR}/agent-#{n}"
        process.start
        begin
          process.poll_for_exit(10)
        rescue ChildProcess::TimeoutError
          process.stop
        end
      end
    end
  end
end
