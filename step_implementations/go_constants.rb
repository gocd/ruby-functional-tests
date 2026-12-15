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

require 'socket'

class GoConstants
  GO_VERSION = ENV['GO_VERSION'] || '16.11.0'

  # e.g. 'localhost' when running against a local development server, whose Rails only allows local host names
  HOSTNAME = ENV['GO_SERVER_HOSTNAME'] || Socket.gethostname
  IPADDRESS = Socket.getaddrinfo(Socket.gethostname, 'echo', Socket::AF_INET)[0][3]
  SERVER_PORT = ENV['GO_SERVER_PORT'] || '8253'
  SERVER_BASE_URL = "http://#{HOSTNAME}:#{SERVER_PORT}/go".freeze

  RUN_ON_DOCKER = ENV['RUN_ON_DOCKER']
  SERVER_DIR = if RUN_ON_DOCKER
                 File.expand_path('godata')
               else
                 Dir["target/go-server-#{GO_VERSION}"].find { |f| File.directory?(f) }
               end
  AGENT_DIR = Dir["target/go-agent-#{GO_VERSION}"].find { |f| File.directory?(f) }
  SERVER_MEM = ENV['GAUGE_GO_SERVER_MEM'] || '512m'
  SERVER_MAX_MEM = ENV['GAUGE_GO_SERVER_MAX_MEM'] || '1024m'
  LDAP_SERVER_IP = 'localhost:10389'.freeze
  DEVELOPMENT_MODE = !ENV['GO_PIPELINE_NAME']
  GO_PIPELINE_COUNTER = ENV['GO_PIPELINE_COUNTER'] || '0'
  TEMP_DIR = '/tmp/materials'.freeze
  GAUGE_AGENT_DIR = 'target/gauge_agents'.freeze
  CONFIG_PATH = 'resources/config'.freeze

  HELIXTEAMHUB_USERNAME = ENV['HELIXTEAMHUB_USERNAME'] || 'username'
  HELIXTEAMHUB_PASSWORD = ENV['HELIXTEAMHUB_PASSWORD'] || 'password%^'

  # For the agent bootstrapper JVM (the process managed by the Tanuki wrapper / container entrypoint)
  AGENT_BOOTSTRAPPER_SYSTEM_PROPERTIES = %w[
    -Dgo.gauge.agent=true
  ].freeze

  # For the agent JVM itself, which is forked by the bootstrapper and does not inherit the bootstrapper's properties
  AGENT_SYSTEM_PROPERTIES = %w[
    -Dgo.agent.status.api.enabled=false
    -Dagent.get.work.delay=500
    -Dagent.get.work.interval=500
    -Dagent.ping.delay=500
    -Dagent.ping.interval=500
  ].freeze

  SERVER_SYSTEM_PROPERTIES = %W[
    -Dgo.gauge.server=true
    -Dcruise.material.update.interval=3000
    -Dcruise.material.update.delay=1000
    -Dcruise.produce.build.cause.interval=1000
    -Dcruise.produce.build.cause.delay=1000
    -Dmaterial.update.idle.interval=1000
    -Dcruise.agent.service.refresh.interval=5000
    -Dgo.spa.refresh.interval=2000
    -Dagent.connection.timeout=50
    -Dcruise.unresponsive.job.warning=1
    -Dgocd.server.logback.debug=true
    -Dcruise.server.port=#{SERVER_PORT}
    -Dplugin.cd.go.contrib.elastic-agent.docker.log.level=debug
    -Dplugin.cd.go.authentication.ldap.log.level=debug
    -Dplugin.com.thoughtworks.gocd.authorization.ldap.log.level=debug
    -Xms#{SERVER_MEM}
    -Xmx#{SERVER_MAX_MEM}
    #{ENV['ADDITIONAL_SERVER_SYSTEM_PROPERTIES']}
  ].freeze
end
