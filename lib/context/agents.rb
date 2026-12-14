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
      @docker_agent_images = {}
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

    # docker_image names one of the fetched docker agent images to run, rather than selecting one by job run instance
    def create_agents(count, docker_image: nil)
      (1..count.to_i).each do |n|
        create_agent(n, docker_image)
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

    def run_agent_on_docker(identifier, image_name = nil)
      if image_name
        # Other images are tested in turn, so keep their files, and remove this image again when the agent is destroyed
        manifest = DockerManifestParser.new('target/docker-agent').select_image_named(image_name)
        manifest.load_into_docker(keep_other_files: true)
        @docker_agent_images[identifier] = "#{manifest.image}:#{manifest.tag}"
      else
        # Other than when testing each agent image in turn, the first is enough
        manifest = DockerManifestParser.new('target/docker-agent').select_image_info_at(0)
        manifest.load_into_docker
      end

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

    def create_agent(n, docker_image = nil)
      if GoConstants::RUN_ON_DOCKER
        run_agent_on_docker(n, docker_image)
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
        image = @docker_agent_images.delete(n)
        sh %(docker image rm #{image} || true) if image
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
