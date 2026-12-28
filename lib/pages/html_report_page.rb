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


module Pages
  # The report within resources/html-report, either within a frame or opened directly
  class HtmlReportPage < AppBase
    element :details, 'a', text: 'Details'

    def verify_rendered(title)
      page.assert_selector('h1', text: title, exact_text: true)
      page.assert_selector('#sibling-script', text: 'sibling script ran')
      page.assert_selector('#sibling-data', text: '3 tests passed')
      page.assert_selector('h1', style: { color: 'rgb(1, 2, 3)' })
      page.document.synchronize do
        loaded = page.evaluate_script("document.getElementById('sibling-image').naturalWidth > 0")
        raise Capybara::ExpectationNotMet, 'Image within report not loaded' unless loaded
      end
    end

    # Browsers can scroll links in job tabs underneath GoCD's own header, where they can't be clicked
    def open_details
      details.execute_script('this.click()')
    end

    def verify_embedded_script_ran
      page.assert_selector('#embedded-script', text: 'embedded script ran')
      page.assert_selector('#storage', text: 'storage available')
    end

    def attempts_to_access_gocd
      page.assert_selector('#status', text: 'finished', wait: 20)
      page.all('#attempts dt').map(&:text).zip(page.all('#attempts dd').map(&:text)).to_h
    end
  end
end
