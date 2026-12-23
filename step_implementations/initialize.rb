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

require 'rubygems'
require 'bundler'
require 'test/unit'
require 'ostruct'
require 'singleton'
require 'ladle'
require 'open3'
require 'json'
require 'json_builder'
require 'deep_merge'
require 'uri'
require 'rbconfig'
Bundler.setup(:default)
Bundler.require

require 'fileutils'
require_relative 'go_constants'
require_relative '../lib/helpers/api_builder'

$LOAD_PATH << File.expand_path('../../lib', __FILE__)
require 'helpers/spec_helper'
include Test::Unit::Assertions

Gauge.configure do |config|
  config.include Helpers::SpecHelper
  config.include Helpers::GoUrlHelper
  config.include Helpers::Wait
  config.screengrabber = -> {
    file = File.open(Capybara.page.save_screenshot, 'rb')
    file_content = File.binread(file.path)
    #FileUtils.rm_r 'screenshots', force: true
    return file_content
 }
end

Capybara.configure do |config|
  config.save_path = 'screenshots'
  # Capybara's "rapid" mode (default for values > 30 chars) appends the middle of the value via JS without firing an
  # input event, so a Mithril redraw can reset the input to its model value, losing those characters. Always type instead.
  config.default_set_options = { rapid: false }
end

Capybara.register_driver :selenium do |app|
  browser = (ENV['browser'] || 'firefox').to_sym
  config = case browser
           when :firefox
             ::Selenium::WebDriver::Firefox::Service.driver_path = `which geckodriver`.chomp
             options = ::Selenium::WebDriver::Firefox::Options.new
             options.args << "--headless" if RbConfig::CONFIG['host_os'] =~ /linux/
             options.web_socket_url = true # BiDi, to report errors from the page (see below)
             { browser: browser, options: options }
           else
             chromedriver_path = `which chromedriver`.chomp
             ::Selenium::WebDriver::Chrome::Service.driver_path = chromedriver_path
             ::Selenium::WebDriver::Chromium::Service.driver_path = chromedriver_path
             ::Selenium::WebDriver::Edge::Service.driver_path = chromedriver_path
             { browser: browser }
           end
  driver = Capybara::Selenium::Driver.new(app, **config)
  report_browser_errors(driver.browser) if browser == :firefox
  driver
end

# When the browser crashes (e.g. "Failed to decode response from marionette"), every later step fails with "Tried to run
# command without establishing a connection", so start another rather than failing the rest of the specs too
def restart_browser_if_unusable
  driver = Capybara.current_session.driver
  driver.browser.window_handles
rescue StandardError => e
  raise if driver.nil? # Couldn't even start a browser, so there is nothing to restart
  STDERR.puts "#{Time.now.strftime('%H:%M:%S.%L')} Browser unusable (#{e.class}: #{e.message.lines.first.to_s.strip}), starting another"
  begin
    driver.quit # Always forgets the browser, even if it can't be quit
  rescue StandardError
    # Already gone
  end
  report_browser_errors(driver.browser) if (ENV['browser'] || 'firefox') == 'firefox'
end

# A JS error (e.g. while rendering) can leave a page broken in ways that only show up as a later timeout, so log them
def report_browser_errors(browser)
  browser.script.add_javascript_error_handler do |error|
    next if error.text.to_s.start_with?('downloadable font:') # Font downloads interrupted by navigating away
    frames = (error.stack_trace || {})['callFrames'] || []
    where  = frames.first(5).map { |f| "#{f['functionName']} (#{f['url'].to_s.split('/').last}:#{f['lineNumber']})" }
    STDERR.puts "#{Time.now.strftime('%H:%M:%S.%L')} Browser JS error: #{error.text}#{" at #{where.join(' < ')}" unless where.empty?}"
  end
  browser.script.add_console_message_handler do |message|
    STDERR.puts "#{Time.now.strftime('%H:%M:%S.%L')} Browser console #{message.level}: #{message.text}" if %w[error warn].include?(message.level.to_s)
  end
rescue StandardError => e
  STDERR.puts "Not reporting browser errors: #{e}"
end

Capybara.default_driver = :selenium

before_suite do
  go_server.start
  go_server.wait_to_start
end

after_suite do
  write_to_file("non_tested_apis.json", APIBuilder.build_non_tested)
  go_server.stop
  %x(rm -rf target/go_state) unless ENV['GO_PIPELINE_NAME']
  unless GoConstants::DEVELOPMENT_MODE or !GoConstants::RUN_ON_DOCKER
    # Try and keep docker usage down on DINDed agents
    sh %(docker image prune -a -f || true)
  end
end

def write_to_file(filename, data)
begin
  file = File.open("reports/#{filename}", "w+")
  file.chmod(0755)
  file.write(data)
rescue IOError
ensure
  file.close if file
end
end

before_scenario do
  restart_browser_if_unusable
end

after_scenario do
  restart_browser_if_unusable
  app_base_page.logout
  # The logout page redirects to the login page via a 5s JS timer. Navigate away so that timer can't fire and hijack
  # the next scenario's first browser navigation (often ~5s later due to config reload sleeps in setup)
  Capybara.page.driver.browser.navigate.to('about:blank')
ensure
  # Even if the browser fails, so the next scenario doesn't start with this one's (e.g. secured) config
  basic_configuration.reset_config
end
