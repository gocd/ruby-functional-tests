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

step 'Verify report is rendered in tab <tab>' do |tab|
  job_details_page.within_tab(tab) { verify_report }
end

step 'Verify entire report is visible in tab <tab>' do |tab|
  job_details_page.on_tab(tab)
  job_details_page.wait_till_event_occurs_or_bomb 10, "Tab #{tab} is not as tall as the report" do
    break if job_details_page.tab_height(tab) > 3000
  end
end

step 'Verify report is rendered' do
  verify_report
end

step 'Verify page in tab <tab> cannot access GoCD' do |tab|
  job_details_page.within_tab(tab) do
    verify_blocked ['read page', 'create access token', 'read framed page', 'read parent page']
  end
end

step 'Verify page cannot access GoCD' do
  verify_blocked ['read page', 'create access token', 'read framed page']
end

def verify_report
  html_report_page.verify_rendered 'Test report'
  html_report_page.verify_embedded_script_ran
  html_report_page.open_details
  html_report_page.verify_rendered 'Test report details'
end

def verify_blocked(attempts)
  results = html_report_page.attempts_to_access_gocd
  assert_equal attempts, results.keys
  assert_equal [], results.reject { |_, result| result.start_with?('blocked') }.to_a

  # The page can't tell whether requests it isn't allowed to see the response of were successful
  response = Helpers::HTTP.raising.get http_url('/api/current_user/access_tokens'), nil,
                                       { accept: 'application/vnd.go.cd+json' }.merge(basic_configuration.header)
  descriptions = JSON.parse(response.body)['_embedded']['access_tokens'].map { |token| token['description'] }
  assert_not_includes descriptions, 'created by artifact'
end
