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

AGENTS_API_VERSION = 'application/vnd.go.cd+json'.freeze
AGENT_JOB_HISTORY_VERSION = 'application/vnd.go.cd+json'.freeze

step 'Add environment <env> to any <count> Idle agents - Using Agents API' do |_environment, _count|
  agents_with_state('Idle')[0.._count.to_i - 1].each do |agent|
    begin
      try_patch_agent(agent['uuid'], "{\"environments\": [\"#{_environment}\"]}")
    rescue Faraday::ClientError, Faraday::ServerError => err
      scenario_state.put('api_response', err.response)
      raise "Patch agents info call failed with response code #{err.response.status} and the response body - #{err.response.body}"
    end
  end
end

step 'Add environment <env> to all Idle agents - Using Agents API' do |_environment, _count|
  agents_with_state('Idle').each do |agent|
    begin
      patch_agent(agent['uuid'], "{\"environments\": [\"#{_environment}\"]}")
    rescue Faraday::ClientError, Faraday::ServerError => err
      scenario_state.put('api_response', err.response)
      raise "Patch agents info call failed with response code #{err.response.status} and the response body - #{err.response.body}"
    end
  end
end

step 'Verify <label_count> instances of <pipeline_name> <stage_name> <job_name> <status> - Using Agents Api' do |label_count, _pipeline_name, stage_name, job_name, status|
  offset = 0
  while (label_count.to_i - offset) > 0
    pipeline_counter = label_count.to_i - offset
    current_page_size = pipeline_counter > 10 ? 10 : pipeline_counter
    hit_agent_history_api_and_verify_response(scenario_state.self_pipeline, stage_name, status, pipeline_counter, label_count.to_i, offset, current_page_size, job_name)
    offset += 10
  end
end

step 'Verify any operation on agents return code <code> - Using Agents Api' do |expected_code|
  actual_code = try_patch_agent(agents_with_state('Idle')[0]['uuid'], "{\"agent_config_state\": [\"Disabled\"]}").status
  assert_equal expected_code.to_i, actual_code, "Response code not expected. Actual code : #{actual_code}"
end

step 'Verify last job <pipeline_name> <stage_name> <job_name> <status> - Using Agents Api' do |_pipeline_name, stage_name, job_name, status|
  agents_with_state('Idle').each do |agent|
    api_end_point = http_url("/api/agents/#{agent['uuid']}/job_run_history")
    begin
      response = Helpers::HTTP.raising.get api_end_point, nil, { accept: AGENT_JOB_HISTORY_VERSION }.merge(basic_configuration.header)
      response_json = JSON.parse(response.body)
      assert_equal scenario_state.self_pipeline, response_json['jobs'].first['pipeline_name']
      assert_equal status, response_json['jobs'].first['result']
      assert_equal stage_name, response_json['jobs'].first['stage_name']
      assert_equal job_name, response_json['jobs'].first['job_name']
      assert_equal 1, response_json['jobs'].first['stage_counter'].to_i
    rescue Faraday::ClientError, Faraday::ServerError => err
      raise "Pipeline Status call to #{api_end_point} failed with response code #{err.response.status} and the response body - #{err.response.body}"
    end
  end
end

step 'Verify there are <num> agents with state <state>' do |num,state|
  assert_equal num.to_i, agents_with_state(state).map.size
end

step 'With <count> live agents - teardown' do |count|
  as_admin do
    all_agents = all_agent_uuids
    disable_all_agents(all_agents)
    # Stop anything the scenario left building. Otherwise destroying the agents abandons the jobs (still "building" on a
    # dead agent until rescheduled later), and the server refuses to delete the agents, leaving them around for later specs.
    cancel_stages_building_on_agents
    go_agents.destroy_agents count
    try_delete_all_agents(all_agents)
  end
end

def agents_building
  JSON.parse(all_agents_info.body)['_embedded']['agents'].select { |agent| agent['build_details'] }
end

def cancel_stages_building_on_agents(timeout = 30)
  building = agents_building
  return if building.empty?

  # e.g. .../go/pipelines/<pipeline>/<counter>/<stage>/<stage counter>
  stages = building.map { |agent| agent.dig('build_details', '_links', 'stage', 'href').split('/').last(4).join('/') }.uniq
  p "Cancelling stages still building at teardown: #{stages.join(', ')}"
  stages.each do |stage|
    Helpers::HTTP.quiet.post http_url("/api/stages/#{stage}/cancel"), '',
                             { accept: 'application/vnd.go.cd+json', 'X-GoCD-Confirm' => 'true' }.merge(basic_configuration.header)
  end

  deadline = Time.now + timeout
  sleep 0.5 while agents_building.any? && Time.now < deadline
  p "Agents still building #{timeout}s after cancelling their stages; continuing teardown anyway" if agents_building.any?
end

def all_agents_info
  Helpers::HTTP.raising.get http_url('/api/agents'), nil, { accept: AGENTS_API_VERSION}.merge(basic_configuration.header)
end

def all_agent_uuids
  all_agents = JSON.parse(all_agents_info.body)['_embedded']['agents']
  all_agents.map! do |agents|
    agents['uuid']
  end
  all_agents
end

def disable_all_agents(all_agents)
  try_bulk_update_agent(%({"uuids": #{all_agents}, "agent_config_state" : "disabled"}))
end

def try_delete_all_agents(all_agents)
  Helpers::HTTP.quiet.delete(http_url("/api/agents"), nil,
                             { accept: AGENTS_API_VERSION, content_type: 'application/json' }.merge(basic_configuration.header)) do |req|
    req.body = %({"uuids": #{all_agents}})
  end
end

def patch_agent(agent_uuid, patch_request)
  Helpers::HTTP.quiet.patch http_url("/api/agents/#{agent_uuid}"),
                            patch_request,
                            { accept: AGENTS_API_VERSION, content_type: 'application/json' }.merge(basic_configuration.header)
end

def try_patch_agent(agent_uuid, patch_request)
  Helpers::HTTP.quiet.patch http_url("/api/agents/#{agent_uuid}"),
                            patch_request,
                            { accept: AGENTS_API_VERSION, content_type: 'application/json' }.merge(basic_configuration.header)
end

def try_bulk_update_agent(patch_request)
  Helpers::HTTP.quiet.patch http_url("/api/agents"),
                            patch_request,
                            { accept: AGENTS_API_VERSION, content_type: 'application/json' }.merge(basic_configuration.header)
end

def agents_with_state(state)
  JSON.parse(all_agents_info.body)['_embedded']['agents'].select do |agents|
    agents['agent_state'] == state
  end
end

def hit_agent_history_api_and_verify_response(pipeline_name, stage_name, status, _pipeline_counter, count, offset, current_page_size, job_name)
  agents_with_state('Idle').each do |agent|
    begin
      api_end_point = "/api/agents/#{agent['uuid']}/job_run_history?page_size=10" + (offset == 0 ? '' : '&offset=' + offset.to_s)
      response      = Helpers::HTTP.raising.get http_url(api_end_point), nil, { accept: AGENT_JOB_HISTORY_VERSION}.merge(basic_configuration.header)
      response_json = JSON.parse(response.body)
      actual_offset = response_json['pagination']['offset']
      actual_total  = response_json['pagination']['total']
      page_size     = response_json['pagination']['page_size']
      jobs_size     = response_json['jobs'].size
      assert_equal offset, actual_offset, "Expected: #{offset} Actual: #{actual_offset}"
      assert_equal count, actual_total, "Expected: #{count} Actual: #{actual_total}"
      assert_equal 10, page_size
      assert_equal current_page_size, jobs_size, "Expected: #{current_page_size} Actual: #{jobs_size}"
      response_json['jobs'].map do |job|
        assert_equal pipeline_name, job['pipeline_name']
        assert_equal status, job['result']
        assert_equal stage_name, job['stage_name']
        assert_equal job_name, job['job_name']
        assert_equal 1, job['stage_counter'].to_i
      end
    rescue Faraday::ClientError, Faraday::ServerError => err
      raise "Pipeline Status call failed with response code #{err.response.status} and the response body - #{err.response.body}"
    end
  end
end
