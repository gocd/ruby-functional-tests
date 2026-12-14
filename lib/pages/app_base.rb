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

require 'site_prism'
require 'capybara/dsl'

module Pages
  class AppBase < SitePrism::Page
    include Helpers::Wait
    include Helpers::GeneralHelper
    include Helpers::GoUrlHelper

    # Wrap a load_validation result so that failures report where the browser actually ended up
    def load_check(passed)
      return true if passed

      [false, "#{self.class.name} not loaded; browser is at #{page.current_url} (title: #{page.title.inspect})"]
    end

    # Lists are re-fetched and re-rendered after each change, which can be slow on a busy CI host
    LIST_WAIT = 15

    # A single query for the collapsible panel header containing an element with the given test id and exact text. As
    # one query, Capybara can simply re-run it if the list is re-rendered (e.g. by the SPA's periodic refresh), rather
    # than failing on stale elements when iterating over separately found headers.
    def collapse_header_xpath(value_test_id, value, within: '')
      "#{within}//div[@data-test-id='collapse-header'][.//*[@data-test-id='#{value_test_id}'][normalize-space(.)='#{value}']]"
    end

    # The texts of all elements matching the selector. Retried as a whole if the list is re-rendered while reading them,
    # which would otherwise fail on stale elements.
    def texts_of(selector, within: page)
      page.document.synchronize { within.all(selector, wait: 0).map(&:text) }
    end

    # Saving a form goes via the server, which can be slow on a busy CI host. Wait until it has responded: the form has
    # closed (saved), or an error is shown.
    def wait_for_form_save(submit_button_selector, timeout: 30)
      page.document.synchronize(timeout) do
        next if page.has_no_selector?(submit_button_selector, wait: 0)
        next if page.has_selector?("div[data-test-id='flash-message-alert']", wait: 0)

        raise Capybara::ExpectationNotMet, "Form submitted with #{submit_button_selector} neither closed nor showed an error"
      end
    end

    # Mithril batches redraws into the next animation frame, so after typing, the rendered state (enabled buttons, handlers
    # bound to the typed value) can lag behind the DOM input. Our callback runs after any frame callbacks already queued.
    def wait_for_redraw
      page.evaluate_async_script('requestAnimationFrame(() => requestAnimationFrame(arguments[0]))')
    end

    def resize
      page.driver.browser.manage.window.resize_to(1240, 1024)
    end

    def reload_page
      page.driver.browser.navigate.refresh
    end

    def logout
      page.driver.browser.navigate.to(http_url('/auth/logout'))
    end

    def menu_item_visible(item)
      page.find('#app-menu').has_css?('a', text: item.upcase)
    end

    def hover_on_admin
      page.find('#app-menu').find('a', text: 'ADMIN').hover
    end

    def replace_element_value(element_to_be_replaced, replace_by_value)
      element_to_be_replaced.send_keys [:control , 'a']  #use :command when testing on a mac box
      element_to_be_replaced.send_keys :backspace
      element_to_be_replaced.send_keys replace_by_value
    end
  end
end
