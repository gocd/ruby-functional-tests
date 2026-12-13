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
  class Login < AppBase
    set_url "#{GoConstants::SERVER_BASE_URL}/auth/login"

    element :username, '[data-test-id="form-field-input-username"]'
    element :password, '[data-test-id="form-field-input-password"]'

    element :current_user, '[data-test-id="username"]'
    element :login_error, '[data-test-id="flash-message-alert"]'

    load_validation { load_check(has_username?) }

    def signin(user, pwd = 'badger')
      username.set(user)
      password.set(pwd)
      page.find_button('Sign in', disabled: false).click
    end

    def signin_success(user)
      current_user.assert_text(/\A#{Regexp.escape(user)}\z/i)
      scenario_state.put 'current_user', user
    end

    def signin_failure(message)
      wait_until_login_error_visible(wait: 10)
      login_error.assert_text(message)
    end
  end
end
