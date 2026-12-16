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
  class GeneralSettingsPage < AppBase
    element :global_save, 'button[data-test-id="save"]'
    element :global_cancel, 'button[data-test-id="cancel"]'
    element :task_save, 'button[data-test-id="save-pipeline-group"]'
    element :task_cancel, 'button[data-test-id="cancel-button"]'
    elements :save_messages, 'div[data-test-id="flash-message-success"]'
    element :error_message, 'div[data-test-id="flash-message-alert"]'
    element :add_parameter_button, 'button[data-test-id="add-param"]'
    element :confirm_change, 'button[data-test-id="primary-action-button"]'

    def on_tab(tab_name)
      # need to differentiate materials tab link from materials spa link
      page.find('ul[class^="index__tabs__"] a', text: tab_name.upcase, wait: 5).click
      # Tabs are client-side routes (the snake_cased tab name), so wait for the route to actually change, unless leaving
      # the current tab first needs unsaved changes to be confirmed or discarded
      route = %r{/#{tab_name.downcase.scan(/[a-z0-9]+/).join('_')}\z}
      page.document.synchronize(10) do
        next if page.current_url =~ route
        next if page.has_selector?('button[data-test-id="primary-action-button"]', wait: 0)

        raise Capybara::ExpectationNotMet, "Expected to switch to the #{tab_name} tab, but still at #{page.current_url}"
      end
    end

    # Pipeline, stage and job settings share one page; navigating between them only re-routes, so wait for the
    # destination's tabs (e.g. 'PERMISSIONS' only exists for a stage, 'JOB SETTINGS' for a job)
    def wait_for_tab(tab_text)
      page.assert_selector('ul[class^="index__tabs__"] a', text: tab_text, wait: 10)
    end

    def confirm_discard_changes
      confirm_change.click
      page.assert_no_selector('button[data-test-id="primary-action-button"]')
    end

    # Saving clears the previous result indicator in the save button, then shows a success or failure one when done
    def save_changes
      global_save.click
      wait_for_redraw
      page.assert_selector('button[data-test-id="save"]:not([disabled]) [data-test-id="update-successful"], ' \
                           'button[data-test-id="save"]:not([disabled]) [data-test-id="update-failure"]', wait: 30)
    end

    def add_env_variable(variable_name, variable_value)
      page.find('button[data-test-id="add-plain-text-variables-btn"]').click
      page.find_all('input[data-test-id="env-var-name"]').last.set(variable_name)
      page.find_all('input[data-test-id="env-var-value"]').last.set(variable_value)
    end

    def add_sec_env_variable(variable_name, variable_value)
      page.find('button[data-test-id="add-secure-variables-btn"]').click
      page.find_all('input[data-test-id="secure-env-var-name"]').last.set(variable_name)
      page.find_all('input[data-test-id="secure-env-var-value"]').last.set(variable_value)
    end

    def get_message
      save_messages.map(&:text).join("\n")
    end

    def verify_secure_variables_table_row(key)
      page.all('input[data-test-id="secure-env-var-name"]')
          .find {|element| element.value === key}
    end

    def verify_variables_table_row(key, value)
      page.all('div[data-test-id="environment-variable-wrapper"]').find do |parent|
        parent.find('input[data-test-id="env-var-name"]').value === key && parent.find('input[data-test-id="env-var-value"]').value === value
      end
    end

    def verify_parameters_table_row(key, value)
      page.find('tbody')
          .find_all('tr')
          .each do |tr|
        return tr.find('input[data-test-id^="form-field-input-param-name-"]').value == key && tr.find('input[data-test-id^="form-field-input-param-value-"]').value == value
      end
    end

    def verify_reset_button_exist?
      has_global_cancel?
    end

    def unpause_pipeline
      page.find("button[data-test-id='page-header-unpause-btn'").click
    end

    def open_tab(tab)
      page.find('a', text: tab).click
    end

    def set_parameter(index, env_name, env_value)
      page.find("#params > table:nth-child(1) tr:nth-child(#{index}) td .environment_variable_name").set(env_name)
      page.find("#params > table:nth-child(1) tr:nth-child(#{index}) td .environment_variable_value").set(env_value)
      save.click
    end

    def add_parameter(name, value)
      params_row = page.find('table[data-test-id="table"] tbody').all('tr').last
      params_row.find("input[data-test-id^='form-field-input-param-name-']").set(name)
      params_row.find("input[data-test-id^='form-field-input-param-value-']").set(new_pipeline_dashboard_page.interpolate_from_scenario_state(value))
    end

    def error_message_for_field(element)
      element.sibling('span[class*="forms__form-error-text___"]').text
    end

    # Saving a task saves the whole pipeline. Wait until that's done, when the modal either closes or shows why it can't
    # save, so the next step doesn't act on the page while the modal is still saving or closing.
    def save_task
      task_save.click
      page.document.synchronize(LIST_WAIT) do
        next if page.has_no_css?("[data-test-id='modal-title']", wait: 0)
        next if page.has_css?("[data-test-id='modal-body'] span[class*='forms__form-error-text___'], " \
                              "[data-test-id='modal-body'] [data-test-id^='flash-message-']", wait: 0)

        raise Capybara::ExpectationNotMet, 'Expected the task to be saved, or why not to be shown'
      end
    end
  end
end
