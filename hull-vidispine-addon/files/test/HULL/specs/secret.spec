# Secrets

Test creation of objects and features.

* Prepare default test case for kind "Secret"

## Render and Validate
* Render
* Expected number of "11" objects were rendered
* Validate

## Metadata
* Check basic metadata functionality

## Defaulting

* Render

* All test objects have key "data§default_inline_1" with Base64 encoded value of "Default Inline 1"
* All test objects have key "data§default_file_1.json" with Base64 encoded value of "\{\"name\":\"i am default_file_1.json\"\}"

* Set test object to "release-name-hull-test-defaults_no_overwrite"
* Test Object has key "data§default_inline_2" with Base64 encoded value of "Default Inline 2"
* Test Object has key "data§default_file_2.yaml" with Base64 encoded value of "name: \"i am default_file_2.yaml\""

* Set test object to "release-name-hull-test-defaults_overwrite"
* Test Object has key "data§default_inline_2" with Base64 encoded value of "Concrete Inline 2"
* Test Object has key "data§default_file_2.yaml" with Base64 encoded value of "name: \"i am concrete_file_2.yaml\""

## Templating
* Render
* Set test object to "release-name-hull-test-no_templating"
* Test Object has key "data§concrete_file_3_templated.yaml" with Base64 encoded value of "name: \"i am concrete_file_3.yaml\"\ntemplating: \"General Custom Label 1\""
* Test Object has key "data§concrete_file_3_untemplated.yaml" with Base64 encoded value of "name: \"i am concrete_file_3.yaml\"\ntemplating: \"\{\{ .Values.hull.config.general.metadata.labels.custom.general_custom_label_1 \}\}\""

## Transformation
* Render
* Set test object to "release-name-hull-test-transformation_resolved"
* Test Object has key "data§concrete_file_4_resolved.txt" with Base64 encoded value of "This is a text file with a pointer to a transformation."

## Database Secrets
* Prepare default test case for this kind including suites "databasesecrets"
* Render

* Set test object to "release-name-hull-test-auth"
* Test Object has key "data§AUTH_BASIC_POSTGRES_ADMINUSERNAME" with Base64 encoded value of "@admin"
* Test Object has key "data§AUTH_BASIC_POSTGRES_ADMINPASSWORD" with Base64 encoded value of "#p@ss: word"
* Test Object has key "data§AUTH_BASIC_POSTGRES_USERNAMESPOSTFIX" with Base64 encoded value of "@PGServer"
* Test Object has key "data§AUTH_BASIC_SQLSERVER_ADMINPASSWORD" with Base64 encoded value of "0123"
* Test Object has key "data§AUTH_BASIC_RABBITMQ_PASSWORD" with Base64 encoded value of "p #ss"
* Test Object has key "data§CLIENT_COMP_POSTGRES_ID" with Base64 encoded value of "~"
* Test Object has key "data§CLIENT_COMP_POSTGRES_SECRET" with Base64 encoded value of "!secret"

* Set test object to "release-name-hull-test-comp-postgres"
* Test Object has key "data§AUTH_BASIC_DATABASE_NAME" with Base64 encoded value of "comp_postgres"
* Test Object has key "data§AUTH_BASIC_DATABASE_USERNAME" with Base64 encoded value of "app_user"
* Test Object has key "data§AUTH_BASIC_DATABASE_PASSWORD" with Base64 encoded value of "'quoted' & #hash"
* Test Object has key "data§database-connectionString" with Base64 encoded value of "Server=postgres.example;Port=5432;Database=comp_postgres;User ID=app_user@pgserver;Password='quoted' & #hash"
* Test Object has key "data§rabbitmq-connectionString" with Base64 encoded value of "amqp://guest:p #ss@rabbitmq.example:5672/vhost"
* Test Object has key "data§app.conf" with Base64 encoded value of "key: value\nother: # no comment"

* Set test object to "release-name-hull-test-comp-mssql"
* Test Object has key "data§AUTH_BASIC_DATABASE_NAME" with Base64 encoded value of "CompMssql"
* Test Object has key "data§AUTH_BASIC_DATABASE_USERNAME" with Base64 encoded value of "AppUser"
* Test Object has key "data§AUTH_BASIC_DATABASE_PASSWORD" with Base64 encoded value of "yes"
* Test Object has key "data§database-connectionString" with Base64 encoded value of "Data Source=sqlserver.example,1433;Initial Catalog=CompMssql;MultipleActiveResultSets=true;User ID=AppUser;Password=yes;Connect Timeout=60"

* Set test object to "release-name-hull-test-comp-emptyport"
* Test Object has key "data§AUTH_BASIC_DATABASE_PASSWORD" with Base64 encoded value of "1e3"
* Test Object has key "data§database-connectionString" with Base64 encoded value of "Server=emptyport.example;Port=5432;Database=compemptyport;User ID=appuser;Password=1e3"

* Set test object to "release-name-hull-test-endpoint-ports"
* Test Object has key "data§postgres" with Base64 encoded value of "5432"
* Test Object has key "data§sqlserver" with Base64 encoded value of "1433"
* Test Object has key "data§emptyport" with Base64 encoded value of "5432"

___

* Clean the test execution folder