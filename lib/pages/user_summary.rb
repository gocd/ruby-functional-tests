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
  class UserSummary < AppBase
    set_url "#{GoConstants::SERVER_BASE_URL}/admin/users"

    element :import_user, "[data-test-id='pageActions']"
    element :search_result, "[data-test-id='table-body']"
    element :submit_add_user, '[data-test-id="button-add"]'
    element :user_list, '.list_table.sortable_table'
    element :username, "[data-test-id='user-username']"
    element :edit_panel, '.edit_panel'
    element :btn_disable, 'button', text: 'Disable'
    element :btn_enable, 'button', text: 'Enable'
    element :btn_role, 'button', text: 'Roles'
    element :roles_panel, '#roles_panel'
    element :admin, 'span', text: 'Go System Administrator'
    element :add_role, '.apply_resources'
    element :message_after_adding_role, '#message_pane'
    element :add_new_role, "input[name='new_role']"

    load_validation { load_check(has_import_user?) }

    def search_for(user)
      import_user.click
      page.find("input[placeholder='Search user..']", wait: 5).set(user)
      page.find_button('Search', disabled: false).click
    end

    def add_user_at(row)
      (search_result wait: 5).all("[data-test-id='table-row']").last.find('input[type="radio"]').set(true)
      submit_add_user.click
    end

    def select_user(user)
      (username text: user, exact_text: true).ancestor("[data-test-id='user-row']").find("input[type='checkbox']").set(true)
    end

    def deselect_all_users
      page.all("[data-test-id='user-row']").each do |user|
        user.find("input[type='checkbox']").set(false)
      end
    end

    def select_users(users_list)
      deselect_all_users
      users_list.split(',').each do |user|
        select_user(user)
      end
    end

    def enable(user)
      select_user(user)
      page.find_button('Enable', disabled: false).click
    end

    def disable
      page.find_button('Disable', disabled: false).click
    end

    # A single query for the user's row, so Capybara can re-run it whenever the user list is re-fetched and re-rendered
    def user_row_xpath(user)
      "//*[@data-test-id='user-row'][.//*[@data-test-id='user-username'][normalize-space(.)='#{user}']]"
    end

    def assert_user_enabled(user, enabled)
      page.assert_selector(:xpath, "#{user_row_xpath(user)}//*[@data-test-id='user-enabled'][normalize-space(.)='#{enabled ? 'Yes' : 'No'}']", wait: 15)
    end

    def assert_success_message(message)
      page.find("[data-test-id='flash-message-success']", wait: 15).assert_text(message, exact: true)
    end

    def assert_error_message(message)
      page.find("[data-test-id='flash-message-alert']", wait: 15).assert_text(message, exact: true)
    end

    def promote_to_admin(user)
      select_user(user)
      page.find_button('Roles', disabled: false).click
      page.find("[data-test-id='form-field-input-admins']").click
      page.find_button('Apply', disabled: false).click
      assert_success_message('Roles are updated successfully!')
      # The user list is re-fetched afterwards; wait for it, as re-rendering it would clear any later selections
      assert_user_roles(user, ['admins'])
    end

    def admin?(user, expected = 'Yes')
      (username text: user, exact_text: true).ancestor("[data-test-id='user-row']").find("[data-test-id='is-admin-text']").text.eql? expected
    end


    def role_disabled_message(role)
      page.find("[data-test-id='form-field-input-#{role.strip}']").ancestor('.selectors').find('.tristate_disabled_message').text
    end

    def role_enabled?(role)
      !page.find("[data-test-id='form-field-input-#{role.strip}']").ancestor('.selectors').has_css?('.tristate_disabled_message')
    end

    def click_on_roles(roles_list)
      click_roles(roles_list)
    end

    def click_roles(roles_list)
      roles_list.split(',').each do |role|
        page.find("[data-test-id='form-field-input-#{role.strip}']").click
      end
    end

    def add_roles_to_users(roles_list, users_list)
      select_users(users_list)
      page.find_button('Roles', disabled: false).click
      click_on_roles(roles_list)
      page.find_button('Apply', disabled: false).click
    end

    def get_user_roles(user)
      (username text: user, exact_text: true).ancestor("[data-test-id='user-row']").find("[data-test-id='user-roles']").text
    end

    # Each role (GoCD or plugin) is rendered as its own span, inside the cell's and the role list's wrapper spans
    def user_role_names(user)
      (username text: user, exact_text: true).ancestor("[data-test-id='user-row']")
        .all("[data-test-id='user-roles'] > span > span > span").map { |role| role.text.strip }
    end

    # Applying roles re-fetches and re-renders the user list, so wait for the roles to (no longer) show up
    def assert_user_roles(user, roles, assigned: true, timeout: 15)
      page.document.synchronize(timeout) do
        actual = user_role_names(user)
        mismatched = assigned ? roles - actual : roles & actual
        raise Capybara::ExpectationNotMet, "User #{user} roles #{actual} #{assigned ? 'missing' : 'still include'} #{mismatched}" unless mismatched.empty?
      end
    end

    def add_new_roles_to_users(new_role, users)
      users.split(',').each do |user|
        select_user(user)
      end
      page.find_button('Roles', disabled: false).click
      page.find("input[placeholder='Add role']").set(new_role)
      wait_for_redraw # the Add button is only enabled, and bound to the typed name, once re-rendered
      page.find_button('Add', disabled: false).click
      # Adding creates the role asynchronously, then adds it (selected) to the list Apply sends; wait for that first
      page.assert_selector("[data-test-id='form-field-input-#{new_role}']", wait: 15)
      page.find_button('Apply', disabled: false).click
    end

    def delete_users_from_db(users)
      payload = '{"enabled":"false"}'
      users.split(',').each do |user|
        Helpers::HTTP.raising.patch http_url("/api/users/#{user}"), payload,
                                    { content_type: 'application/json', accept: 'application/vnd.go.cd+json' }.merge(basic_configuration.header)

        Helpers::HTTP.raising.delete http_url("/api/users/#{user}"), nil,
                                     { content_type: 'application/json', accept: 'application/vnd.go.cd+json' }.merge(basic_configuration.header)
      end
    end
  end
end
