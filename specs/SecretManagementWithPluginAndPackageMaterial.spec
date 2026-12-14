SecretManagementWithPluginAndPackageMaterial
=======

Setup of contexts
* Prepare secret config json "secrets.json" with secrets "password: secret, repo: file_repo"
* Setup file based yum repo - setup
* Package Repository configuration - setup
* Using pipeline "pipeline_with_many_material" - setup
* With "1" live agents - setup
* Capture go state "SecretManagementWithPluginMaterial" - setup

SecretManagementWithPluginAndPackageMaterial
-------

tags: secret_management, pluggable-scm, plugin-material

* Create secret config "test" for secret file "secrets.json" rules "allow:pluggable_scm:test_*, allow:package_repository:yum_repo" - Using Secret Config API
* Create dummy git repo
* Open Pluggable SCM page
* Edit scm "test_github"
* Set scm username as "user" and password as "{{SECRET:[test][password]}}"
* Save scm

* On Swift Dashboard Page
* Edit pipeline "pipeline_with_many_material"
* Open "Materials" tab - On Pipeline settings page
* Select add new material of type "Plugin Materials"
* Select scm plugin "JGit plugin" and scm "test_github"
* Enter destination directory "scm"
* Save material
* Select add new material of type "Package Materials"
* Select repository "yum_repo" and package "go-agent"
* Save material

Edit the repository only once a pipeline uses its package. GoCD doesn't update the repository of packages not yet
used by a pipeline when the repository is edited, so a package material added afterwards would use the old URL.

* Open Package repositories page
* Edit package repository "yum_repo"
* Enter repo url as "file:///tmp/packagerepo/{{SECRET:[test][repo]}}"
* Click save - Already on Package Repositories tab

* On Swift Dashboard Page
* Looking at pipeline "pipeline_with_many_material" - On Swift Dashboard page
* Trigger pipeline - On Swift Dashboard page
* Wait for "180" seconds till pipeline completed - On Swift Dashboard page
* Verify stage "defaultStage" is "passed" - On Swift Dashboard page


Teardown of contexts
____________________
* Capture go state "SecretManagementWithPluginMaterial" - teardown
* Logout - from any page
* With "1" live agents - teardown
* Setup file based yum repo - teardown
