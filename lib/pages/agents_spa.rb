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
  class AgentsSPA < AppBase
    set_url "#{GoConstants::SERVER_BASE_URL}/agents"

    element :agents_head, "div[data-test-id='tab-content-0'] table[data-test-id='table'] > thead > tr"
    element :agents_table, "[data-test-id='table']"
    elements :agents_row, "div[data-test-id='tab-content-0'] table[data-test-id='table'] > tbody > tr"
    elements :agents_column, "div[data-test-id='tab-content-0'] table[data-test-id='table'] > tbody > tr > td"
    elements :agents_menu, "div[data-test-id='tab-content-0'] > div > div > div > div"
    element :agent_menu, '#agents div header div div.columns.medium-7.large-7 ul'
    element :filter_agent, "[data-test-id='form-field-input-search-for-agents']"
    elements :agents_summary, '#agents > div > div.header-panel > div.agents-search-panel > div.show-for-large > ul > li'
    element :elastic_agents_tab, "a[data-test-id='tab-header-1']"
    element :elastic_agents_info_panel, "div[data-test-id='tab-content-1'] > div div > div"
    elements :elastic_agents_row, "div[data-test-id='tab-content-1'] table[data-test-id='table'] > tbody > tr"

    load_validation { load_check(has_filter_agent?(wait: 20)) }

    def select_all_agents
      wait_until_agents_menu_visible(wait: 5)
      agents_head.find('input[type="checkbox"]').set(true)
    end

    def select_agent_at(row)
      wait_until_agents_menu_visible(wait: 5)
      agents_row[row].find('input[type="checkbox"]').set(true)
    end

    def select_agent_with_status(status)
      agents_table.all('td', text: status).first.ancestor("[data-test-id='table-row']").find('input[type="checkbox"]').set(true)
    end

    def listed_agents_count
      reload_page
      wait_until_agents_menu_visible(wait: 5)
      agents_row.size
    end

    def listed_elastic_agents_count
      reload_page
      switch_to_elastic_agents_tab
      wait_until_elastic_agents_info_panel_visible(wait: 5)
      elastic_agents_row.size
    end

    def get_agents_count(state)
      (agents_column exact_text: state).size
    end

    def add_resource(resource)
      agents_menu[0].find("div[data-test-id='association']").find('input[type="text"]').set(resource)
      agents_menu[0].find("div[data-test-id='association']").find_button('Add', disabled: false).click
    end

    def set_resource(resource, value)
      agents_menu[0].find("div[data-test-id='association'] input[type='checkbox'][data-test-id='form-field-input-#{slugify(resource)}']").set(value)
    end

    def verify_column(row_number, column_name, collection, error_message)
      assert_equal collection.split(',').map(&:strip).sort, agents_spa_page.get_listed_agents(column_name)[row_number.to_i - 1].split(',').map(&:strip), error_message
    end

    def set_environment(environment, value)
      agents_menu[0].find("div[data-test-id='association'] input[type='checkbox'][data-test-id='form-field-input-#{environment}']").set(value)
    end

    def apply_changes
      agents_menu[0].find("div[data-test-id='association']").find_button('Apply', disabled: false).click
      assert_success_message('updated for') # don't reload until the update request has completed
      reload_page
    end

    def click_on(action)
      agents_menu[0].find_button(action, disabled: false).click
      wait_until_agents_menu_visible(wait: 5)
    end

    # Enable/Disable/Delete selected agents, waiting for the request to complete (e.g. "Disabled 1 agent")
    def perform(action, confirm: action.casecmp?('delete'))
      click_on action.upcase
      page.find("button[data-test-id='primary-action-button']").click if confirm
      assert_success_message("#{action.capitalize}d ")
    end

    def assert_success_message(text)
      page.assert_selector("[data-test-id='flash-message-success']", text: text, wait: 10)
    end

    def summary_count(label)
      page.find("[data-test-id='key-value-value-#{slugify(label)}']").find('span').text
    end

    def get_listed_agents(column_name)
      column = column_index(column_name)
      agents_row.map { |row| row.find("td:nth-child(#{column})").text }
    end

    # Waits for the agent's status, which only updates once the agents list is re-fetched after an action
    def assert_agent_status(row, status)
      page.assert_selector("div[data-test-id='tab-content-0'] table[data-test-id='table'] > tbody > tr:nth-child(#{row}) > td:nth-child(#{column_index('Status')})", exact_text: status)
    end

    def column_index(column_name)
      agents_head.all('th').map(&:text).index(column_name.upcase) + 1
    end

    def get_message
      find('#agents > div > div.header-panel > div.row.expanded.message > div').text
    end

    def sort_by(column)
      agents_head.find('th', text: column.upcase).find('span').click
    end

    def filter_by(search_string)
      filter_agent.set(search_string)
      wait_until_agents_summary_visible(wait: 5)
    end

    def wait_till_agent_status_is(status, row)
      wait_till_event_occurs_or_bomb 120, "Expected agent at #{row} to move to status #{status} by now" do
        reload_page
        wait_until_agents_menu_visible(wait: 5)
        break if agents_spa_page.get_listed_agents('Status')[row.to_i - 1] == status
      end
    end

    def wait_till_agents_are_pending(count)
      wait_till_event_occurs_or_bomb 120, "Expected #{count} agents be registered by now" do
        reload_page
        wait_until_agents_menu_visible(wait: 5)
        break if get_agents_count('Pending') == count.to_i
      end
    end

    def wait_till_agents_are_idle(count)
      wait_till_event_occurs_or_bomb 120, "Expected #{count} agents be registered by now" do
        reload_page
        wait_until_agents_menu_visible(wait: 5)
        break if get_agents_count('Idle') == count.to_i
      end
    end

    def slugify(value)
      value.downcase.strip.gsub(/[ _]+/, '-').gsub(/[^\w-]/, '')
    end

    def switch_to_elastic_agents_tab
      elastic_agents_tab.click
    end
  end
end
