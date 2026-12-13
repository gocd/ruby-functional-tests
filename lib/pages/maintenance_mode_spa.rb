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
  class MaintenanceModePage < AppBase
    set_url "#{GoConstants::SERVER_BASE_URL}/admin/maintenance_mode"
    element :settings_save, 'button[data-test-id="button-save"]'
    element :maintenance_mode_switch, 'label[data-test-id="switch-paddle"]'
    element :in_progress_subsystems, 'div[data-test-id="in-progress-subsystems"]'
    element :flash_message, "div[data-test-id='flash-message-success']"

    load_validation { load_check(has_maintenance_mode_switch?) }

    def maintenance_complete?
      page.has_css?('div', text: 'GoCD Server has no running subsystems.')
    end

    def maintenance_in_progress?
      page.has_css?('div', text: 'Some subsystems of GoCD are still in progress.')
    end

    def maintenance_mode_enabled?(wait = 2)
      page.has_css?('div', text: /GoCD Server has no running subsystems|Some subsystems of GoCD are still in progress/, wait: wait)
    end

    def assert_stage_in_progress(pipeline, pipeline_counter, stage, stage_counter)
      reload_page
      in_progress_subsystems.assert_selector(cancel_stage_button(pipeline, pipeline_counter, stage, stage_counter), wait: 10)
    end

    def assert_stage_not_in_progress(pipeline, pipeline_counter, stage, stage_counter)
      reload_page
      # A cancelled stage stays listed (as "Canceling..") until its agent has actually killed the job, so rely on the page
      # polling (~10s) to notice it disappear, rather than a point-in-time check
      in_progress_subsystems.assert_no_selector(cancel_stage_button(pipeline, pipeline_counter, stage, stage_counter), wait: 60)
    end

    def cancel_stage(pipeline, pipeline_counter, stage, stage_counter)
      in_progress_subsystems.find(cancel_stage_button(pipeline, pipeline_counter, stage, stage_counter)).click
      flash_message.assert_text("Stage #{stage} successfully cancelled.")
    end

    def cancel_stage_button(pipeline, pipeline_counter, stage, stage_counter)
      "button[data-test-id='cancel-stage-btn-for-#{pipeline}/#{pipeline_counter}/#{stage}/#{stage_counter}']"
    end

    def switch_maintenance_mode
      maintenance_mode_switch.click
      settings_save.click
    end

    def shows_running_mdu_for_material(name)
      page.has_css?('div[data-test-id="key-value-value-name"]', text: name)
    end

    def maintenance_mode_banner_shown?
      page.has_css?('div[data-test-id="maintenance-mode-banner"]')
    end

    def disable_maintenance_mode
      switch_maintenance_mode if maintenance_mode_enabled?(0)
    end
  end
end
