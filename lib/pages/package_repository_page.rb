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
  class PackageRepositoryPage < AppBase
    set_url "#{GoConstants::SERVER_BASE_URL}/admin/package_repositories"

    REPO_PANEL = "div[data-test-id='package-repository-panel']".freeze
    REPO_NAME = "#{REPO_PANEL} > div[data-test-id='collapse-header'] span[data-test-id='key-value-value-name']".freeze
    PACKAGE_PANEL = "div[data-test-id='package-panel']".freeze

    element :msg, "div[data-test-id='flash-message-success']"
    element :info, "div[data-test-id='flash-message-info']"
    element :error, "div[data-test-id='flash-message-alert']"
    element :confirm_delete, "button[data-test-id='button-delete']"
    element :press_ok, "button[data-test-id='button-ok']"
    element :add_package_repo_button, "div[data-test-id='pageActions'] button"
    element :name_field, "input[data-test-id='form-field-input-name']"
    element :package_repo_url, "input[data-test-id='input-for-Repository URL']"
    element :package_repo_username, "input[data-test-id='input-for-UserName']"
    element :package_repo_password, "input[data-test-id='input-for-Password']"
    element :package_spec, "input[data-test-id='input-for-Package Spec']"
    element :save_button, "button[data-test-id='button-save']"
    element :package_repo_plugin, "select[data-test-id='form-field-input-plugin']"
    element :search, "input[data-test-id='search-box']"
    element :modal_body, "div[data-test-id='modal-body']"
    element :check_connection_button, "button[data-test-id='button-check-connection']"

    load_validation { load_check(has_add_package_repo_button?) }

    # The plugin checks the connection itself, which can take a couple of seconds on a busy machine
    def check_connection_and_assert_success(msg)
      check_connection_button.click
      page.assert_selector("div[data-test-id='flash-message-success']", text: msg, wait: LIST_WAIT)
    end

    def assert_repo_listed(repo_name)
      page.assert_selector(REPO_NAME, exact_text: repo_name)
    end

    def assert_repo_not_listed(repo_name)
      page.assert_no_selector(REPO_NAME, exact_text: repo_name)
    end

    def toggle_repo_panel(repo_name)
      panel = find_repo_panel(repo_name)
      find_collapsible_header(repo_name).click if panel['data-test-element-state'] == 'collapsed'
    end

    def open_pkg_repo_configuration(pkg_repo)
      toggle_repo_panel(pkg_repo)
      find_collapsible_body(pkg_repo).find("h5[data-test-id='configuration-details-header']").click
    end

    def pkg_repo_config(pkg_repo, id)
      find_collapsible_body(pkg_repo).find("span[data-test-id='#{id}']")
    end

    def pkg_config(pkg_name, id)
      find_package_panel(pkg_name).find("span[data-test-id='#{id}']")
    end

    def button_add_package(pkg_repo)
      find_collapsible_header(pkg_repo).find("button[data-test-id='package-create']")
    end

    def find_package_panel(pkg_name)
      page.find("#{PACKAGE_PANEL} span[data-test-id='package-id']", exact_text: pkg_name).ancestor(PACKAGE_PANEL)
    end

    def assert_package_listed(pkg_name)
      page.assert_selector("#{PACKAGE_PANEL} span[data-test-id='package-id']", exact_text: pkg_name)
    end

    def assert_package_not_listed(pkg_name)
      page.assert_no_selector("#{PACKAGE_PANEL} span[data-test-id='package-id']", exact_text: pkg_name)
    end

    def clone_pkg_repo(pkg_repo)
      find_collapsible_header(pkg_repo).find("button[data-test-id='package-repo-clone']").click
    end

    def edit_pkg_repo(pkg_repo)
      find_collapsible_header(pkg_repo).find("button[data-test-id='package-repo-edit']").click
    end

    def delete_pkg_repo(pkg_repo)
      find_collapsible_header(pkg_repo).find("button[data-test-id='package-repo-delete']").click
    end

    def clone_pkg(pkg_name)
      find_package_panel(pkg_name).find("button[data-test-id='package-clone']").click
    end

    def edit_pkg(pkg_name)
      find_package_panel(pkg_name).find("button[data-test-id='package-edit']").click
    end

    def delete_pkg(pkg_name)
      find_package_panel(pkg_name).find("button[data-test-id='package-delete']").click
    end

    def show_usages_pkg(pkg_name)
      find_package_panel(pkg_name).find("button[data-test-id='package-usages']").click
    end

    private

    # A single waiting find on the repo's name, so it retries until the list (re-)renders, and never trips over other repos
    def find_repo_panel(name)
      page.find(REPO_NAME, exact_text: name).ancestor(REPO_PANEL)
    end

    def find_collapsible_header(name)
      find_repo_panel(name).find(:xpath, "./div[@data-test-id='collapse-header']")
    end

    def find_collapsible_body(name)
      find_repo_panel(name).find(:xpath, "./div[@data-test-id='collapse-body']")
    end
  end
end
