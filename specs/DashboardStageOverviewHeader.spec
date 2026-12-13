DashboardStageOverviewHeader
============

Setup of contexts

* Secure Configuration - setup
* Login as "admin" - setup
* Using pipeline "pipeline-run-till-file-exists" - setup
* With "1" live agents - setup
* Capture go state "DashboardStageOverviewHeader" - setup

DashboardStageOverviewHeader
------------

tags: stage-overview, UI, refresh

* Looking at pipeline "pipeline-run-till-file-exists" - On Swift Dashboard page
* Trigger pipeline - On Swift Dashboard page
* Create a "stopjob" file and validate pipeline completed
* Verify stage "defaultStage" is "Passed" for counter "1" with pipeline label "1" - On Swift Dashboard page

* Open stage overview for stage "defaultStage" - On Swift Dashboard page
* Verify stage overview has header "pipeline-run-till-file-exists" "1" "defaultStage" "1"
* Verify stage overview renders stage triggered by "admin"
* Verify stage overview renders triggered by time and duration
* Verify stage overview renders rerun stage button in enabled state
* Verify stage overview renders stage settings button in enabled state

* Go to stage settings page from stage overview and verify page url for stage "defaultStage"

* On Swift Dashboard Page
* Looking at pipeline "pipeline-run-till-file-exists" - On Swift Dashboard page
* Open stage overview for stage "defaultStage" - On Swift Dashboard page

* Go to stage details page from stage overview and verify page url for stage "defaultStage" "1"

* On Swift Dashboard Page
* Looking at pipeline "pipeline-run-till-file-exists" - On Swift Dashboard page
* Open stage overview for stage "defaultStage" - On Swift Dashboard page

* Rerun stage from stage overview
* Verify stage overview has header "pipeline-run-till-file-exists" "1" "defaultStage" "2"

* Verify stage overview renders cancel stage button in enabled state

* Cancel stage from stage overview

* Verify stage overview renders stage cancelled by "admin"
* Verify stage overview renders cancelled by time

* Go to stage details page from stage overview and verify page url for stage "defaultStage" "2"

* On Swift Dashboard Page
* Looking at pipeline "pipeline-run-till-file-exists" - On Swift Dashboard page
* Open stage overview for stage "defaultStage" - On Swift Dashboard page


* Logout and login as "view"
* On Swift Dashboard Page
* Looking at pipeline "pipeline-run-till-file-exists" - On Swift Dashboard page

* Open stage overview for stage "defaultStage" - On Swift Dashboard page
* Verify stage overview has header "pipeline-run-till-file-exists" "1" "defaultStage" "2"
* Verify stage overview renders stage triggered by "admin"
* Verify stage overview renders triggered by time and duration
* Verify stage overview renders rerun stage button in disabled state
* Verify stage overview renders stage settings button in disabled state

* Go to stage details page from stage overview and verify page url for stage "defaultStage" "2"

Teardown of contexts
____________________
* Capture go state "DashboardStageOverviewHeader" - teardown
* With "1" live agents - teardown
