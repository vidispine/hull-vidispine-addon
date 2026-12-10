# The hull-vidispine-addon chart

This helm chart is used to provide Vidispine specific functionality to Helm charts that are built upon the HULL library.

## The hull-install and hull-configure job

The `hull-install` and `hull-configure` jobs are special Kubernetes jobs included in this addon chart `hull-vidispine-addon.yaml` which can be enabled or disabled via configuration. They can communicate with custom APIs to create entities which are needed for the product to function fully in the given system.

Typically there are two general scenarios for installing a Vidispine product:
- installation in a Vidispine only environment (e.g. VidiNet, MediaLogger standalone) with
  - registration in Vidispine 
- installation in a Vidispine enterprise environment with
  - registration in Authentication Service
  - registration in ConfigPortal
but the `hull-install` and `hull-configure` jobs can communicate with a large number of APIs in general.

Technically the `hull-install` and `hull-configure` jobs run as so-called Helm hook, this means that the whole installation process pauses while the job runs. The major technical difference between `hull-install` and `hull-configure` is that `hull-install` is a Kubernetes job exectuted initially **before the main pods of the application have started up** and `hull-configure` is executed **after the main pods of the application have started up**. Only on successful execution of both jobs (if enabled) the installation itself becomes successful.

From a functional perspective the **`hull-install` job is used to create the necessary prerequisites to run an application in the Kubernetes cluster** and the **`hull-configure` job being the counterpart is mostly used to configure the installed applications themselves**. It's main purpose is therefore to communicate with APIs that the product provides during its installation to apply initial configuration. Prominent uses are to add default metadata to a ConfigPortal installation that was created within the same Helm Chart or initialize VidiCore via its API after setup. Technically it is the same process as running the `hull-install` job, the only difference is that it will only apply configuration of `subresources` that are tagged with `stage: post-install`. If no `stage` tag or `stage: pre-install` is given for a subresource it will be handled by the `hull-install` job by default. 

**Note that the `hull-install` job is enabled by default and `hull-configure` is not enabled by default. To enable `hull-configure` you need to both enable the `hull-configure` `job` and identically named `serviceaccount`**

## The database migration jobs 

To simplify the creation of database migration jobs, there exists a template for a ServiceAccount and Jobs. These templates are called `hull-database`and are by default disabled:

```
hull:
  objects:
    serviceaccount:
      hull-database:
        enabled: false
        annotations:
          helm.sh/hook: pre-install,pre-upgrade
          helm.sh/hook-weight: "-10"
          helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded,hook-failed
    job:
      hull-database:
        enabled: false
        annotations:
          helm.sh/hook: pre-install,pre-upgrade
          helm.sh/hook-weight: "-10"
          helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded,hook-failed
```

 Database migrations typically need to be executed prior to the main apps starting, this is why the weight of the helm hook has been set to -10. 

 If you are using database migration jobs, you should create ServiceAccounts for the individual Jobs and have the Jobs source the `hull-database` job and the ServiceAccounts the `hull-database` ServiceAccount. This is the example of the AuthService database migration jobs:

```
hull:
  objects:
    serviceaccount:
      authservice-create-db:
        sources: 
        - hull-database
      
      authservice-reset-db:
        sources: 
        - hull-database
    job:
      authservice-create-db:
        sources:
        - hull-database
        pod: _HT/hull.vidispine.addon.library.component.job.database:COMPONENT:"authservice":TYPE:"create"
      authservice-reset-db:
        enabled: false
        sources:
        - hull-database
        pod: _HT/hull.vidispine.addon.library.component.job.database:COMPONENT:"authservice":TYPE:"reset"
```

This way the timing of database migrations is automatically set correctly.

## Execution and Configuration

The `hull-install` and `hull-configure` jobs run as PowershellCore containers and execute a pre-configured Powershell script. The configuration for the script is derived from the configuration specified in `hull-vidispine-addon.values.yaml` at 

```yaml
hull:
  config:
    general:
      data:
        installation:
```

To define entities that shall be created, updated or deleted in an API, you need to provide the `endpoint`, `subresource` and `entity` to identify the target of the operation. 

For example, in `https://host.docker.internal/authservice/v1/Client/configportalclient`  
- the `endpoint` is `https://host.docker.internal/authservice` 
- the `subresource` is `v1/Client` and
- the `entity` is `configportalclient` 

To mimic this tree structure the configuration is built around this three-part way of specifying API paths. The configuration section `installation` hence has the following structure:

| Parameter                       | Description                                                     | Defaults                 |                  Example |
| ------------------------------- | ----------------------------------------------------------------| -----------------------------| -----------------------------------------|
| `config` | Additional configuration options.<br><br>Key: <br>One of the allowed options defined in <br>`<configSpec>`<br><br>Value: <br>The configuration options value | `customCaCertificates`<br>`preScript`<br>`postScript`<br>`productUris`<br>`debug`
| `endpoints` | Dictionary of endpoints to communicate with.<br><br>Key: <br>Key for entry in dictionary `endpoints`<br><br>Value: <br>The endpoint definition in form of a `<endpointSpec>` | `10_vidicore:`<br>`20_authservice:`<br>`30_configportal:`

### ConfigSpec
Describes configuration options. <br>Has exclusively the following sub-fields: <br><br>`customCaCertificates`<br>`certificateSecrets`<br>`preScript`<br>`postScript`<br>`productUris`<br>`debug`<br>`licenses`

| Parameter                       | Description                                                     | Defaults                 |                  Example |
| ------------------------------- | ----------------------------------------------------------------| -----------------------------| -----------------------------------------|
| `customCaCertificates` | An optional dictionary of custom ca certificates that are being mounted into the`hull-install` and `hull-configure` pods. Presence of certificates may be required for proper communication with the authentication service.
| `certificateSecrets` | An optional dictionary of keys and secret configurations for certificates that should be included as custom CA certificates at runtime. The keys will be used to create the `volumeMount` name using the schema `cert-<KEY>-<FILENAME>`and the file name of the secrets entry that is mounted into the `/usr/local/share/ca-certificates` folder under the name `custom-ca-certificates-<KEY>-<FILENAME>`.<br><br>Each secret configuration under a key needs the following entries:<br>- `secretName`: the complete name of the secret<br>- `fileNames`: an array of filenames/`data` keys which are to be mounted | `certificateSecrets:`<br>&#160;&#160;`opensearch:`<br>&#160;&#160;&#160;&#160;`secretName:`&#160;`opensearch-node-certs`<br>&#160;&#160;&#160;&#160;`fileNames:`<br>&#160;&#160;&#160;&#160;-&#160;`cert.tls`
| `preScript` | A Powershell script to be executed before the installation jobs endpoints are processed. 
| `postScript` | A Powershell script to be executed after the installation jobs endpoints are processed. 
| `productUris` | Product URIs that are can be used in conjunction with the transformations that populate authentication client data such as `hull.vidispine.addon.coruris` and `hull.vidispine.addon.producturis`. <br><br>When populated the entries here will be manipulated according to the transformation and are added to the fields where the transformation is applied. <br><br>Note that this can be automatically populated by a `hull.util.transformation.tpl` from the `hull.config.general.data.endpoints` fields like in the example. | `[]` | `productUris:`<br>`-`&#160;`https://myapp`<br>`-`&#160;`https://myappalternativehost`<br><br>or<br><br>`productUris:`<br>&#160;&#160;`_HULL_TRANSFORMATION_:`<br>&#160;&#160;&#160;&#160;`NAME:`&#160;`hull.util.transformation.tpl`<br>&#160;&#160;&#160;&#160;`CONTENT:`&#160;`"`<br>&#160;&#160;&#160;&#160;&#160;&#160;`[`<br>&#160;&#160;&#160;&#160;&#160;&#160;`{{-`&#160;`(index`&#160;`.`&#160;`\"PARENT\").Values.hull.config.general.data.endpoints.configportal.uri.api`&#160;`-}},`<br>&#160;&#160;&#160;&#160;&#160;&#160;`{{-`&#160;`(index`&#160;`.`&#160;`\"PARENT\").Values.hull.config.general.data.endpoints.configportal.uri.ui`&#160;`-}}`<br>&#160;&#160;&#160;&#160;&#160;&#160;`]"`
| `proxy.httpProxy` | If set to a non empty string, the value is added as environment variable `HTTP_PROXY` to `hull-install` and `hull-configure` installation containers | `""` | `"http://10.161.172.192:3128"`
| `proxy.httpsProxy` | If set to a non empty string, the value is added as environment variable `HTTPS_PROXY` to `hull-install` and `hull-configure` installation containers | `""` | `"http://10.161.172.192:3128"`
| `proxy.noProxy` | If set to a non empty string, the value is added as environment variable `NO_PROXY` to `hull-install` and `hull-configure` installation containers | `""` | `".cluster.local.,.cluster.local,.svc,10.42.0.0/16,10.43.0.0/16"`
| `debug` | Debug configuration options. | `debug:`<br>&#160;&#160;`ignoreEntityRestCallErrors:`&#160;`false`<br>&#160;&#160;`retriesForEntityRestCall:`&#160;`3`<br>&#160;&#160;`retriesForAuthServiceCall:`&#160;&#160;`5` | `debug:`<br>&#160;&#160;`ignoreEntityRestCallErrors:`&#160;`true`<br>&#160;&#160;`retriesForEntityRestCall:`&#160;`1`<br>&#160;&#160;`retriesForAuthServiceCall:`&#160;`1`
| `debug.ignoreEntityRestCallErrors` | If `false`, the `hull-install` and `hull-configure` scripts will stop after an error was encountered and the allowed number of retries was exceeded. To instead ignore errors and provide a list of failed `entities` after execution set this value to `true`, This can be useful for debugging potential issues with Helm Charts. | `false` | `true`
| `debug.retriesForEntityRestCall` | Sets number of retries for each individual GET, PUT, POST and DELETE call before considering the operation failed. | `3` | `1`
| `debug.retriesForEntityRestCall` | Sets number of retries for each individual GET, PUT, POST and DELETE call before considering the operation failed. | `5` | `2`
| `debug.debugInstallerScript` | If enabled, the Installer.ps1 script is not being run embedded in the container but is mounted and run from the hull-install ConfigMap. Normally to not clutter the configuration the script is embedded into the container and cannot be debugged easily without creating new container images. To easily debug `Installer.ps1` script, copy the current script from the `/images/hull-integration/Installer.ps1` file to the ConfigMap `Installer.ps1` inline placeholder. Now when making changes to the ConfigMap entry this will affect the Job that is executed. | `false` | `true`
| `licenses` | Settings for retrieving the chart's license, the `license` entity of `60_productcomponents`. | `licenses:`<br>&#160;&#160;`ignoreMissing:`&#160;`false` | `licenses:`<br>&#160;&#160;`ignoreMissing:`&#160;`true`
| `licenses.ignoreMissing` | If `false`, the `hull-install` job fails when the license of the chart cannot be retrieved (no `OCI_REGISTRY_*` credentials, no `mend/sbom` artifact attached to the chart, or a failing `oras discover` or `oras pull`), so that no chart version is installed without its license.<br><br>Set it to `true` on test systems that run builds produced without a license: the license is then skipped with a log message and the installation continues. | `false` | `true`
| `legacy` | Setttings for legacy compatibility.
| `legacy.defaultServiceAccountIsHook` |  In older versions of the `hull-vidispine-addon`, the `default` ServiceAccount that is being created by HULL was annotated as a Helm hook by the `hull-vidispine-addon`and used for all pods in the Helm chart. This behavior was problematic because the Hook lifecycle was only appropriate for the `hull-vidispine-addon` jobs but not the remaining pods. Furthermore it opposed granular RBAC settings for the `hull-install` Jobs vs. continuously running regular pods. So by now there are different Helm hook ServiceAccounts created for the `hull-install` and `hull-configure` job and the `default` ServiceAccount is not annotated as a Helm hook anymore.<br><br> This setting should **NEVER** be set to `true` for new Helm charts, only for a transition phase it may be useful to set it to `true` to avoid immediate migration issues.<br><br>Since HULL `1.37.0` the `default` ServiceAccount is only rendered when `hull.config.general.createDefaultRbacTriplet` is `true` (or `hull.objects.serviceaccount.default.enabled` is set explicitly). With this setting `true` and the `default` ServiceAccount not rendered, HULL fails the rendering with an error naming `hull.objects.serviceaccount.default.annotations`, instead of silently dropping the hook annotations. Set `createDefaultRbacTriplet: true` alongside this setting while it is still needed. | `false` | `true`
### EndpointSpec
Describes an endpoint which is communicated with. <br>Has exclusively the following sub-fields: <br><br>`endpoint`<br>`auth`<br>`extraHeaders`<br>`stage`<br>`subresources`

| Parameter                       | Description                                                     | Defaults                 |                  Example |
| ------------------------------- | ----------------------------------------------------------------| -----------------------------| -----------------------------------------|
| `endpoint` | The HTTP/HTTPS path to the endpoint API <br><br>If this is not defined, nothing will be attempted to be written to this endpoint | | `https://vpms3testsystem.westeurope.cloudapp.azure.com:19081/Authentication/Core`<br>or<br>`http://dv-ndr-plat4.s4m.de:31060` 
| `auth` | Defines how to authenticate at the given endpoint<br><br>Has one of following keys:<br>`type`<br>`basic`<br>`token`<br>`session` |
| `auth.type` | Defines the explicit type of authentication to use, must be either `session`, `token` or `basic`. If not set the first defined authentication method is used. | | `type:`&#160;`basic`
| `auth.basic` | Defines basic authentication for connecting to API | | `env:`<br>&#160;&#160;`username:`&#160;`VIDICORE_ADMIN_USERNAME`<br>&#160;&#160;`password:`&#160;`VIDICORE_ADMIN_PASSWORD`
| `auth.basic.env.username` | Defines the environment variable that holds the username for basic auth.<br><br>Note:<br>If the `username` to be used is not contained in the automatically created `auth` or pod specific secret, the secret holding the `username` must be mounted to the container to populate the `username` environment variable
| `auth.basic.env.password` | Defines the environment variable that holds the password for basic auth.<br><br>Note:<br>If the `password` to be used is not contained in the automatically created `auth` or pod specific secret, the secret holding the `password` must be mounted to the container to populate the `password` environment variable
| `auth.token` | Defines token authentication parameters for connecting to an API. Up to this point this is always the authentication service but may be a changed to a different service providing tokens. | |`endpoint:`<br>&#160;&#160;`baseUri:`&#160;`_HT/hull.vidispine.addon.library.get.endpoint.uri.info:ENDPOINT:"authservice":URI:"api"`<br>&#160;&#160;`healthCheckSubpath:`&#160;`"/v1/HealthCheck?showDetail=false"`<br>&#160;&#160;`requestSubpath:`&#160;`"/connect/token"`<br>`request:`<br>&#160;&#160;`body:`<br>&#160;&#160;&#160;&#160;`client_id:`&#160;`${env:CLIENT_AUTHSERVICE_INSTALLATION_ID}`<br>&#160;&#160;&#160;&#160;`client_secret:`&#160;`${env:CLIENT_AUTHSERVICE_INSTALLATION_SECRET}`<br>&#160;&#160;&#160;&#160;`grant_type:`&#160;`client_credentials`<br>&#160;&#160;&#160;&#160;`scope:`&#160;`identityscope`<br>&#160;&#160;`headers:`<br>&#160;&#160;&#160;&#160;`Content-Type:`&#160;`"application/x-www-form-urlencoded"`<br>&#160;&#160;&#160;&#160;`Accept:`&#160;`"application/json"`<br>`response:`<br>&#160;&#160;`tokenField:`&#160;`"access_token"`
| `auth.token.endpoint` | Endpoint specification of service to get token from | | `baseUri:`&#160;`_HT/hull.vidispine.addon.library.get.endpoint.uri.info:ENDPOINT:"authservice":URI:"api"`<br>`healthCheckSubpath:`&#160;`"/v1/HealthCheck?showDetail=false"`<br>`requestSubpath:`&#160;`"/connect/token"`
| `auth.token.endpoint.baseUri` | Base Uri of authentication service endpoint to which path suffixes are appended to. | | `baseUri:`&#160;`_HT/hull.vidispine.addon.library.get.endpoint.uri.info:ENDPOINT:"authservice":URI:"api"`
| `auth.token.endpoint.healthCheckSubpath` | If set to a non empty value, a healthcheck is performed before obtaining a token from the endpoint | | `healthCheckSubpath:`&#160;`"/v1/HealthCheck?showDetail=false"`
| `auth.token.endpoint.requestSubpath` | An optional suffix which is appended to `auth. | | `requestSubpath:`&#160;`"/connect/token"`
| `auth.token.request` | Specifics of the request that is being sent to the token authentication service to obtain a token | | `body:`<br>&#160;&#160;`client_id:`&#160;`${env:CLIENT_AUTHSERVICE_INSTALLATION_ID}`<br>&#160;&#160;`client_secret:`&#160;`${env:CLIENT_AUTHSERVICE_INSTALLATION_SECRET}`<br>&#160;&#160;`grant_type:`&#160;`client_credentials`<br>&#160;&#160;`scope:`&#160;`identityscope`<br>`headers:`<br>&#160;&#160;`Content-Type:`&#160;`"application/x-www-form-urlencoded"`<br>&#160;&#160;`Accept:`&#160;`"application/json"`
| `auth.token.request.body` | The body of the request as a dictionary. It will be formatted appropriately matching the `Content-Type` header before sending, eg. to JSON for `Content-Type: application/json`<br><br> To fill in values that are supplied as environment variables, use the syntax `${env:<ENVIRONMENT_VARIABLE_NAME>}` where `<ENVIRONMENT_VARIABLE_NAME>` is the name of the environment variable you want to be substituted in place.| | `client_id:`&#160;`${env:CLIENT_AUTHSERVICE_INSTALLATION_ID}`<br>`client_secret:`&#160;`${env:CLIENT_AUTHSERVICE_INSTALLATION_SECRET}`<br>`grant_type:`&#160;`client_credentials`<br>`scope:`&#160;`identityscope`
| `auth.token.request.headers` | The headers of the authentication token request as a dictionary. | | `Content-Type:`&#160;`"application/x-www-form-urlencoded"`<br>`Accept:`&#160;`"application/json"`
| `auth.token.response` | Information on how to treat the response of a token request to the token authentication service | | `tokenField:`&#160;`"access_token"`
| `auth.token.response.tokenField` | The optional key in the response JSON which holds the authentication token. The token is stored internally and sent with further requests to the endpoint | | `tokenField:`&#160;`"access_token"`
| `auth.session` | Defines session authentication parameters for connecting to an API | |`endpoint:`<br>&#160;&#160;`baseUri:`&#160;`_HT*hull.config.general.data.endpoints.opensearch.uri.dashboards`<br>&#160;&#160;`healthCheckSubpath:`&#160;`""`<br>&#160;&#160;`requestSubpath:`&#160;`"/auth/login"`<br>`request:`<br>&#160;&#160;`body:`<br>&#160;&#160;&#160;&#160;`username:`&#160;`${env:AUTH_BASIC_OPENSEARCH_USERNAME}`<br>&#160;&#160;&#160;&#160;`password:`&#160;`${env:AUTH_BASIC_OPENSEARCH_PASSWORD}`<br>&#160;&#160;&#160;&#160;`grant_type:`&#160;`client_credentials`<br>&#160;&#160;&#160;&#160;`scope:`&#160;`identityscope`<br>&#160;&#160;`headers:`<br>&#160;&#160;&#160;&#160;`Content-Type:`&#160;`"application/json"`<br>&#160;&#160;&#160;&#160;`osd-xsrf:`&#160;`"true"`
| `auth.session.endpoint` | Endpoint specification of service to get session from | | `baseUri:`&#160;`_HT*hull.config.general.data.endpoints.opensearch.uri.dashboards"`<br>`healthCheckSubpath:`&#160;`""`<br>`requestSubpath:`&#160;`"/auth/login"`
| `auth.session.endpoint.baseUri` | Base Uri of authentication service endpoint to which path suffixes are appended to. | | `baseUri:`&#160;`_HT*hull.config.general.data.endpoints.opensearch.uri.dashboards"`
| `auth.session.endpoint.healthCheckSubpath` | If set to a non empty value, a healthcheck is performed before obtaining a token from the endpoint | | `healthCheckSubpath:`&#160;`""`
| `auth.session.endpoint.requestSubpath` | An optional suffix which is appended to `auth. | | `requestSubpath:`&#160;`"/auth/login"`
| `auth.session.request` | Specifics of the request that is being sent to the session authentication service to obtain session cookies | | `body:`<br>&#160;&#160;`username:`&#160;`${env:AUTH_BASIC_OPENSEARCH_USERNAME}`<br>&#160;&#160;`password:`&#160;`${env:AUTH_BASIC_OPENSEARCH_PASSWORD}`<br>`headers:`<br>&#160;&#160;`Content-Type:`&#160;`"application/json"`<br>&#160;&#160;`osd-xsrf:`&#160;`"true"`
| `auth.session.request.body` | The body of the request as a dictionary. It will be formatted appropriately matching the `Content-Type` header before sending, eg. to JSON for `Content-Type: application/json`<br><br> To fill in values that are supplied as environment variables, use the syntax `${env:<ENVIRONMENT_VARIABLE_NAME>}` where `<ENVIRONMENT_VARIABLE_NAME>` is the name of the environment variable you want to be substituted in place.| | `username:`&#160;`${env:AUTH_BASIC_OPENSEARCH_USERNAME}`<br>`password:`&#160;`${env:AUTH_BASIC_OPENSEARCH_PASSWORD}`
| `auth.session.request.headers` | The headers of the authentication token request as a dictionary. | | `Content-Type:`&#160;`"application/json"`<br>`osd-xsrf:`&#160;`"true"`
| `stage` | Global stage where the defined `subresources` are processed. Can be overwritten at `subresource` level individually. <br>All subresources are by default processed during execution of the `hull-install` job by setting stage `pre-install` before installation of the main product of the parent Helm Chart. If you for example need to communicate to the API of a product you just installed within the parents Helm chart, set the `stage` to `post-install` and the processing takes places within the `hull-configure` job after the main product installation is done. | `pre-install` | `post-install`
| `extraHeaders` | Globally added extra headers to HTTP calls. Header keys defined on the `endpoint` level will be set for all entities with the headers value when sending HTTP requests. However header values can be overwritten or added individually on the `entity` level via the local `extraHeaders` dictionary. | `` | `extraHeaders:`<br>&#160;&#160;`added_header_1:`&#160;`header_value`<br>&#160;&#160;`added_header_2:`&#160;`another_header_value`
| `subresources` | Dictionary of individual API routes to communicate with.<br><br>Key: <br>Key for entry in dictionary `subresources`<br><br>Value: <br>The subresource definition  in form of a `<subresourceSpec>`

### SubresourceSpec
Describes a subresource on an endpoint which is communicated with. <br>Has exclusively the following sub-fields: <br><br>`apiPath`<br>`typeDescription`<br>`identifierQueryParam`<br>`_DEFAULTS_`<br>`entities`

| Parameter                       | Description                                                     | Defaults                 |                  Example |
| ------------------------------- | ----------------------------------------------------------------| -----------------------------| -----------------------------------------|
| `apiPath` | The relative path of the API on the endpoint | | `v1/Resource/ApiResource` 
| `typeDescription` | Description of the subresource 
| `identifierQueryParam` | OBSOLETE: Use `entity` setting `deleteQueryParams` instead which has precedence over this setting if found. <br><br> Some APIs handle deletion of entities by DELETEing the parent resource and specifying the entity to delete in a query parameter. If the subresource handles DELETEion in that way, the query parameter to use for identifying the object needs to be stated here. If empty or unspecified, DELETE calls will be made to the path which ends with the entities identifier. NOTE: This setting usually needs entity setting 'deleteUriExcludeIdentifier' to be true as well! ||   `"Guid"`
| `stage` | Stage where this `subresource` is processed. Overwrites `stage` from `endpoint` level. <br>All subresources are by default processed during execution of the `hull-install` job by setting stage `pre-install` before installation of the main product of the parent Helm Chart. If you for example need to communicate to the API of a product you just installed within the parents Helm chart, set the `stage` to `post-install` and the processing takes places within the `hull-configure` job after the main product installation is done. | `pre-install` | `post-install`
| `auth` | Allows to override the `endpoint`s `auth` configuration at the `subresource` scope<br><br>Has one of following keys:<br>`basic`<br>`token` 
| `_DEFAULTS_` | Defaults for all `entity` objects defined under this `endpoint`. Can be used to set all `entity` properties to a default value. Technically all `entity` values will be merged on top of the `_DEFAULTS_` | | `_DEFAULTS_:`<br>&#160;&#160;`register:`&#160;`true`<br>&#160;&#160;`overwriteExisting:`&#160;`false`
| `entities` | Dictionary of entities on the subresource to create, modify or delete.<br><br>Key: <br>Key for entry in dictionary `entities`<br><br>Value: <br>The entity definition in form of a `<entitySpec>` 

### EntitySpec
Describes a particular entity on a subresource on an endpoint which is communicated with. <br>Has exclusively the following sub-fields: <br><br>`extraHeaders`<br>`identifier`<br>`getQueryParams`<br>`getUriExcludeIdentifier`<br>`getCustomScript`<br>`noGet`<br>`customGetScriptJsonResponseConfigReplacements`<br>`readConfigFromFile`<br>`readConfigValuesFromFiles`<br>`updateConfigValues`<br>`config`<br>`register`<br>`overwriteExisting`<br>`contentType`<br>`postQueryParams`<br>`putInteadOfPost`<br>`putUriExcludeIdentifier`<br>`putQueryParams`<br>`remove`<br>`deleteUriExcludeIdentifier`<br>`deleteQueryParams`<br>`processNoOp`

| Parameter                       | Description                                                     | Defaults                 |                  Context |                  Example |
| ------------------------------- | ---------------------------------------------------------------| -----------------------------| -----------------------------------------|-----------------------------------------|
| `extraHeaders` | Locally added extra headers to HTTP calls. Header keys defined on the `entity` level have highest precedence, overwriting `extraHeaders` added on the `endpoint` level.  `` | | `GET`<br>`POST`<br>`PUT`<br>`DELETE` |`extraHeaders:`<br>&#160;&#160;`added_header_1:`&#160;`header_value`<br>&#160;&#160;`added_header_2:`&#160;`another_header_value`
| `identifier` | Optional field to specify the objects __identifier__, if not specified or empty the object __identifier__ will be set to the key of the entity. A typical usecase for specifying this explcititly and not using the key is having an object being identified by a GUID but wanting to use a more speaking name for the entity key or utilize the ordering via suitable key names instead of using a non-speaking GUID.' <br><br> The __identifier__ is important for different usecases and can be used accordingly.<br><br> First if making a standard API GET call to determine if the entity already exists, the __identifier__ by default provides the last part of the GET uri, for example `https://host.com/API/notifications/groups/NOTIFICATION-VX-99`. If `noGet` is set, the __identifier__ is not revevant for the GET call because it is not exectuted at all. If `getUriExcludeIndentifier` is set to `true`, the __identifier__ is explicitly not appended to the GET uri. To identify existence of objects with such an API style, it may be required to use a `getCustomScript` (see below) or add the __identifier__ to the `getQueryParams` (see below) to allow identification of the targeted object <br>Analogously, for PUT calls the combination of `putUriExcludeIdentifier: true` and `putUriQueryParams` and for DELETE calls the combination of `deleteUriExcludeIdentifier` and `deleteUriQueryParams` is available to address objects via query parameter identification | | `GET` <br> `POST`<br>`PUT`<br>`DELETE` 
| `getQueryParams` | Query Parameters to add to the Url of a GET command, for example for filtering from a list of objects. This is a key-value style dictionary<br><br>It is a very common scenario that you want to refer to the __identifier__ in your query parameters in case the API identifies objects via query parameter filtering. For this scenario you can use the `$identifier` placeholder in your values and this placeholder will be replaced with the actual identifier (either the value of `identifier` or the objects key if `identifier` is not provided). | | `GET` 
| `getUriExcludeIdentifier` | Normally in a REST style API GET calls include the identifier of the object as the last segment of the URI. By setting this to `true` GET calls will not include the identifier segment. The use of this is for some specific APIs the usual REST style is not used and it may be required to make a GET call to the object resource and process the result via `getCustomScript` functionality or get the object via query parameters with `getQueryParams`.  | `false` | `GET`
| `getCustomScript` | Offers the possibility to provide a custom Powershell script that further processes the result of the GET call. May be used in conjunction with setting `getUriExcludeIdentifier` to true so you can take custom actions given all found existing objects.<br><br>Using a custom script, variables from the outer script can be read and used within the script, so you may find it useful to access the following local variables in the script: <br><br>`$responseGet`: the string result of the GET call<br>`$apiEndpoint`: the apiEndpoint field of the subresource<br>`$entity`: the entity configuration options<br><br>As a further usage improvement, you can add additional properties (names need to be different from well-known properties, best add a `_` prefix to the variable name) to `$entity` configuration which contain Helm templating expressions that are resolved when rendering the chart. Then access these variables via the `$entity` object in the script. Here is an example:<br><br>`entity:`<br>&#160;&#160;`_helm_chart_name_:`&#160;`_HT!{{ (index . "$").Chart.Name }}`<br>&#160;&#160;`_helm_chart_version_:`&#160;`_HT!{{ (index . "$").Chart.Version }}`<br><br> where in the `getCustomScript` you can simply access the current Helm chart name with `$entity._helm_chart_name_` and version with `$entity._helm_chart_version_`<br><br>        The script can return either a boolean value for general success of the GET call (translating to a 200 or 404 status code) or it may return a JSON with additional information useful for adjusting a subsequent PUT or DELETE call. The JSON is allowed to return the following fields that will update the local PowerShell variables accordingly if present:<br><br>`statusCode`: sets the virtual statusCode for further processing<br>`uriPut`: sets the full URI used for putting the `config` content.<br>`uriDelete`: sets the full URI used for deleting the entity.<br>`identifier`: sets the `identifier` for all further PUT or DELETE operations.<br><br>A JSON returned from `getCustomScript` may look like this: `{"statusCode":200, "uriPut":"https://host.com/API/notifications/groups/NOTIFICATION-VX-99"}`<br><br>An example of this coming together is the usage of notifications in VidiCore, to find out whether a particular notification needs to be updated it is required to get a list of all existing notifications and update the POST/DELETE uri to correctly address the targeted resource. See the VidiCore or MediaPortal Helm Chart for the implementation of this. | | `GET`
| `getCustomScriptFromFile` | Provides the possibility to load a custom GET script from a file instead of specifying it inline as with `getCustomScript`. The main reason to to this is to pack the script with the `hull-integration` container to not clutter the `hull-vidispine-addon.yaml` with large scripts. Functionality-wise it behaves the same as `getCustomScript`. Note that when both `getCustomScript` and `getCustomScriptFromFile` are specified, the `getCustomScript` script content takes precedence.<br><br>The path is first looked up in the `hull-integration` container's working directory, which is how scripts packed with the container are referred to (eg. `get-custom-scripts/GetSbomLicense.ps1`). If no file exists there, the path refers to the parent Helm Chart's `files/hull-vidispine-addon/installation/sources` folder, the same way as a `path` directive of `readConfigFromFile` or `updateConfigValues` (eg. `myscript.ps1`, or `scripts/myscript.ps1` for a subfolder). | | `GET`
| `noGet` | If `true` the check for existence is skipped and a PUT or POST is done directly. This is treated same as receiving a 404 on the GET request. | `false` | `GET`
| `customGetScriptJsonResponseConfigReplacements` | An optional dictionary with key value pairs where the keys specify placeholders that are supposed to be contained in the `config` contents and values specify keys in a JSON response from `getCustomScript` which are supposed to be set by the script. <br><br> The idea behind this setting is to allow reading custom data from an API, store the results in a JSON key value dictionary and use the values to dynamically modify the `config` contents. It only works if a) a `getCustomScript` is used, b) the response JSON from the script populates keys with values, c) the `config` contains placeholder keys that are substituted with the JSON response values.<br><br>As an example let us assume a case where it is not possible to address a particular object instance via a GET call with an `identifier` because the `identifier` was dynamically created by a prior call and it is unknown if the object already exists or not. However it is known that for example a `name` property exists on the instances which is also unique for all object instances. To find out if an instance already exists, it may be possible to get a list of all objects of a particular kind and filter them via their `name` property in order to find the instance in question if it already exists, this would be the content of a `customGetScript`. Thus the JSON response from `getCustomScript` could look like this: `{"statusCode":200, "identifier":"123923213123"` in case an instance was already found via its name. Now it becomes possible to setup the <br><br>`customGetScriptJsonResponseConfigReplacements:`<br>&#160;&#160;`'$$identifier$$':`&#160;`identifier`<br><br>and a<br><br>`config:`<br>&#160;&#160;`id:`&#160;`'$$identifier$$'`<br>&#160;&#160;`value:`&#160;`something`<br><br>The value of `$$identifier$$` is then replaced in the `config` and now when doing a PUT call the correct object is being updated:<br><br>`config:`<br>&#160;&#160;`id:`&#160;`'123923213123'`<br>&#160;&#160;`value:`&#160;`something`<br><br> | | `GET`
| `readConfigFromFile` | Allows to either map complete file contents to the `config` value or the contents from a particular JSON key from a file to `config`. The content of this field if provided must be a dictionary which can have the following fields: <br><br>`path`:  mandatory and points to the mounted file's path, the source file can be of any text format. Optionally you can additionally specify `putPath` and/or `postPath` to use different source files depending on PUT or POST case. Note that when specifying `putPath` and/or `postPath` you also need to specify `path` which is resorted to in case the PUT or POST case is not matched with a `putPath` or `postPath`<br> `key`: optional and if specified declares the source files JSON key to import from, for this to work the source file must be a JSON file.<br><br>To use this feature, the file being refered to needs to be mounted into the `hull-install` or `hull-configure` job's pod via providing an additional `volume` and `volumeMount`. | | `POST`<br>`PUT` | `readConfigFromFile:`<br>&#160;&#160;`path:`&#160;`workflow-deploy.json`
| `readConfigValuesFromFiles` | OBSOLETE: Use `updateConfigValues` and set a 'path' instead! <br><br>Allows to either map complete file contents to a target JSON key in `config` or the contents from a particular JSON key from a file to a target JSON key in `config`. The content of this field if provided must be a dictionary where the key is the target JSON key in `config` and the value has two fields: <br><br>`path`:  mandatory and points to the mounted file's path, the source file can be of any text format <br> `key`: optional and if specified declares the source files JSON key to import, for this to work the source file must be a JSON file.<br><br>The difference to `readConfigFromFile` is that `readConfigValuesFromFiles` targets specific keys at JSON root level and does not replace the complete `config`, also you can first insert all of an external file into `config` using `readConfigFromFile` and then overwrite dedicated values using `readConfigValuesFromFiles`.<br><br>To use this feature, the files being refereed to needs to be mounted into the `hull-install` or `hull-configure` job's pod via providing an additional `volume` and `volumeMount`. | | `POST`<br>`PUT` | `readConfigValuesFromFiles:`<br>&#160;&#160;`description:`<br>&#160;&#160;&#160;&#160;`path:`&#160;`workflow-description.txt`<br>&#160;&#160;`definition:`<br>&#160;&#160;&#160;&#160;`path:`&#160;`workflow-definition.json`<br>&#160;&#160;&#160;&#160;`key:`&#160;`Definition`
| `updateConfigValues` | Allows to overwrite a target JSON key in `config` after the `config` has been loaded either from `config` field value or via `readConfigFromFile`. Depending on configuration of an entry here, the source for the overwrite can be either a value given inline or the contents from a particular JSON key from an external file or a complete external file. <br><br>The content of this field if provided must be a dictionary where the key is the target JSON key in `config` and the value has one or more of the following fields: <br><br>`value`: the value to overwrite target `key`s value in `config` with. If provided, `path` and `key` fields are ignored. Optionally you can additionally specify `putValue` and/or `postValue` to use different updates depending on PUT or POST case. Note that when specifying `putValue` and/or `postValue` you also need to specify `value` which is resorted to in case the PUT or POST case is not matched with a `putValue` or `postValue`<br><br>`path`:  points to the mounted file's path, the source file can be of any text format. The `path` is relative to the `files/hull-vidispine-addon/installation/sources` folder and may contain a single subfolder seperated by `/` in the `path` fields value. Same as with `value`, optionally you can additionally specify `putPath` and/or `postPath` to use different source files depending on PUT or POST case. Note that when specifying `putPath` and/or `postPath` you also need to specify `path` which is resorted to in case the PUT or POST case is not matched with a `putPath` or `postPath`<br><br>`forceSubfolder`: By default, when providing a `path` including a subfolder, if the file is not found within a given subfolder in `path`, the script checks whether a file of the same name is found in the root directory `files/hull-vidispine-addon/installation/sources` and loads it if it exists. This allows to provide default files and overwriting them only when needed. However, when a subfolder is used and it shall be enforced that the file must exist in the exact `path` within the subfolder, setting additional property `forceSubfolder` to true will raise an error if the file is not existing instead of checking the root folder for it.<br><br>`key`: optional when `path` is provided and if specified declares the source files JSON key to import from, for this to work the source file must be a JSON file.<br><br>The difference to `readConfigFromFile` is that `updateConfigValues` targets specific keys at JSON root level and does not replace the complete `config`. Also you can first insert all of an external file into `config` using `readConfigFromFile` and then overwrite dedicated values using `updateConfigValues` by referencing a source via `path` or directly via `value`.<br><br>To use this feature with the `path` option, the files being refered to need to be mounted into the `hull-install` or `hull-configure` job's pod via providing an additional `volume` and `volumeMount` which is handled under the hood automatically. Physical files only need to be stored under `files/hull-vidispine-addon/installation/sources` or a direct subfolder of this path. | | `POST`<br>`PUT` | `readConfigValuesFromFiles:`<br>&#160;&#160;`description:`<br>&#160;&#160;&#160;&#160;`path:`&#160;`workflow-description.txt`<br>&#160;&#160;`definition:`<br>&#160;&#160;&#160;&#160;`path:`&#160;`workflows/workflow-definition.json`<br>&#160;&#160;&#160;&#160;`key:`&#160;`Definition`
| `config` | The free-form body of the request. For `contentType` of `application/json` the content of `config` is YAML so when PUTting or POSTing to APIs the content is converted from YAML to JSON and sent with header `Content-Type: application/json`. For `contentType` `application/xml` and `text/plain` the `config` is a string which must resemble proper XML for usage with `contentType` `application/xml`. If there is sensitive data in the `config` you can use the `${env:<ENVIRONMENT_VARIABLE>}` syntax to replace the placeholers with the actual environment variable content during processing. Normally all sensitive data is contained in a charts `auth` secret and since this secret is premounted into the `hull-install` and `hull-configure` containers, the data is accessible and can be referenced without further work. | | `POST`<br>`PUT` | `Name:`&#160;`Publish`<br>`Guid:`&#160;`c9689fe0-a0e9-40d7-af82-500bba342b62`<br>`UseCaseGroupName:`&#160;`Publish`<br>`UseCaseGroupOrderNo:`&#160;`2`<br>`OrderNo:`&#160;`1`<br>`ProductGuid:`<br>`- 62e052b1-6864-4502-87dc-944be4f5d783`<br>`UseCaseType:` `dynamic`<br>`Json:`&#160;`|`<br>&#160;&#160;`{"Overview":{"AllowToggleView":false,`<br>&#160;&#160;`"View":"detailed","Columns":[]},`<br>&#160;&#160;`"Fields:"`<br>&#160;&#160;`[{"Name":"targetStorage","DisplayName":"Target`<br>&#160;&#160;`Storage","Type":"VS_Storage","IsRequired":true,`<br>&#160;&#160;`"InputProperties":{"Storage":"Storage"}},`<br>&#160;&#160;`{"Name":"userSelectableWF",`<br>&#160;&#160;`"DisplayName":"User-Selectable`&#160;`Workflows",`<br>&#160;&#160;`"Type":"Multiple_Workflow",`<br>&#160;&#160;`"IsRequired":true},`<br>&#160;&#160;`{"Name":"userSelectableMetadata",`<br>&#160;&#160;`"DisplayName":"User-Selectable Metadata",`<br>&#160;&#160;`"Type":"CustomInput_MaskedControl"}],"Actions":`<br>&#160;&#160;`[{"IsEnabled":true,"Name":"Edit","OrderNo":1,`<br>&#160;&#160;`"TooltipMessage":"Edit this Publish `<br>&#160;&#160;`Configuration","Type":"edit"},`<br>&#160;&#160;`{"IsEnabled":true,`<br>&#160;&#160;`"Name":"Workflow Designer","OrderNo":3,`<br>&#160;&#160;`"TooltipMessage":"Open Workflow Designer",`<br>&#160;&#160;`"Type":"openWorkflow",`<br>&#160;&#160;`"SystemEndpointName":"workflow designer"}]`<br>&#160;&#160;`,"AllowMultipleConfig":false}`
| `register` | If set to true, the entity will be created or modified | `false` | `POST` <br> `PUT`
| `overwriteExisting` | The default behavior is to not overwrite existing entities in case they already exist. Set this field to `true` to overwrite any existing entity. | `false` | `POST` <br> `PUT`
| `contentType` | The content type header for POST or PUT of the entity `config` and the accept header for all calls. Supported choices are `application/json`, `application/xml` and `text/plain`. Defaults to `application/json`. | `application/json` | `POST` <br> `PUT`
| `postQueryParams` | Query Parameters to add to the Url of a POST command. Not a frequent use case but required to submit for example the `guid` of a UseCaseDefinition to migrate. | | `POST`
| `putInsteadOfPost` | Some APIs use PUTting instead of POSTing for creation of new entities. If the subresource uses PUTting instead of POSTing, set this parameter to `true`. | `false` | `POST` <br> `PUT`
| `multiPartFormData` | Setting this switch to `true` allows to POST single files as multiPartFormData. If `true`, the `config` section is expected to contain a single deliberately named key whose value is the relative file path to the file which is to be POSTed. For example, the following data will post the `myicon.svg` file to the API endpoint: <br><br>`multiPartFormData:`&#160;`true`<br>`config:`<br>&#160;&#160;`files:`&#160;`icons/myicon.svg`<br><br>Physical files need to be stored under `files/hull-vidispine-addon/installation/sources` or a direct subfolder of this path.| `false` | `POST` 
| `putUriExcludeIdentifier` | Some APIs handle PUTting of entities by PUTing to the parent resource and specifying the entity to create in the body. If the subresource handles PUTting in that way, set this parameter to `true`. If `false` or unspecified, PUT calls will be made to the path which ends with the entities __identifier__. | `false` |  `PUT`
| `putQueryParams` | Query Parameters to add to the Url of a PUT command. | | `PUT`
| `remove` | The entity will be DELETEd if it exists. If both `register` and `remove` is true, any found entity is first removed if it exists before it is being created. <br><br>With `noGet: true` existence is not checked, so the DELETE is sent anyway: a 404 answer to it means that the entity did not exist and is not an error, a following `register` creates the entity.  | `false` |  `DELETE`
| `deleteUriExcludeIdentifier` | Some APIs handle DELETEing of entities by calling DELETE to the parent resource and specifying the entity to delete in query params. If the subresource handles DELETEing in that way, set this parameter to `true` and provide the subresource `identifierQueryParam` to identify the entity. If `false` or unspecified, DELETE calls will be made to the path which ends with the entities identifier name.  | `false` |  `DELETE`
| `deleteQueryParams` | Query Parameters to add to the Url of a DELETE command. Not a frequent use case but required to delete an entity in auth service. | `false` |  `DELETE`
| `processNoOp` | Normally when both `register: false` and `remove: false` are set this is equals a no-op where no substantial action is to be done and the complete entity is skipped. In some exceptional and complex cases like the handling of SBOM licenses the whole logic to pull and push SBOM licenses is handled completely by the `getCustomScript`. To enforce execution of a `getCustomScript` with `register: false` and `remove: false` set you need to set `processNoOp: true`. | `false` |  `POST`<br>`PUT`<br>`DELETE`

## Activation and Preconfiguration
Execution of Jobs can generally be selectively enabled or not by setting the `hull.objects.job.<jobKey>.enabled` field to `true` or `false`. 

By default the `hull-install` job is enabled but already pre-configured so that after enabling it not all information needs to be set. Pre-configuration means that:

- the container needed to run the job is defined so that it 
  - automatically loads the configuration section from `hull.config.general.data.installation`
  - loads all certificates provided under `hull.config.general.data.installation.config.customCaCertificates`
- typical endpoints and subresources are predefined so that only entities need to be specified. The predefined subresources for the endpoints are skipped in case the endpoint is not defined. 
  - endpoint with key `10_vidicore` is set up to do basic authentication on the vidispine endpoint defined in `hull.config.general.data.endpoints.vidicore.uri.api` using the `usernanme` and `password` credentials from VidiCore service admin user secret. The actual name of the VidiCore service admin user secret must be provided in the field `hull.config.general.data.endpoints.vidicore.auth.basic.adminUserSecretName` for authentication to be successful.
    - subresources are configured so that creating specific entities works out of the box for them
      - key `10_metadatafields` for inserting metadatafields into Vidispine
      - key `20_metadatafieldgroups` for inserting metadatafieldgroups into Vidispine  
      - keys 
        - `90_itemnotification`
        - `91_collectionnotification`
        - `92_jobnotification`
        - `93_storagenotification`
        - `94_storagefilenotification`
        - `95_filenotification`
        - `96_quotanotification`
        - `97_groupnotification`
        - `98_documentnotification`
        - `99_deletionlocknotification`
        for adding objet type notifications to VidiCore
  - endpoint with key `20_authservice` is set up to do token authentication on the authentication service endpoint defined in `hull.config.general.data.endpoints.authservice.uri.api` using the `installer` credentials from secret `authservice-token-secret`
    - subresources are configured so that creating specific entities works out of the box for them
      - key `10_resources` for inserting scopes into authentication service
      - key `20_clients` for inserting clients into authentication service
      - key `30_roles` for inserting roles into authentication service
  - endpoint with key `30_configportal` is set up to do token authentication on the ConfigPortal  endpoint defined in `hull.config.general.data.endpoints.configportal.uri.api` using the `product` credentials from secret `authservice-token-secret`
    - subresources are configured so that creating specific entities works out of the box for them
      - key `10_products` for inserting products into ConfigPortal
      - key `20_usecasedefinitions` for inserting use-case definitions into ConfigPortal
      - key `25_migrate` for making calls to the UseCaseDefinition Migrate API. Note that for these calls to be successful the `guid` of the UseCaseDefinition needs to be passed under the `guid` key in the `postQueryParams` dictionary.
      - key `30_usecaseconfigurations` for inserting use-case configurations into ConfigPortal
      - key `40_metadata` for inserting metadata definitions into ConfigPortal
      - key `45_metadatagroups` for inserting metadata group definitions into ConfigPortal
      - key `50_roles` for inserting roles into ConfigPortal
      - key `60_productcomponents` for inserting product components such as licenses
      - key `70_mappedgroups` for creating mapped groups
      - key `80_systemendpoints` for inserting system endpoint entries
Some of the keys have a numerical prefix which guarantees the order of execution is in ascending alphanumeric form. This is needed because the Go dict structure used here to store data has all keys ordered this way when retrieving them one by one. If you overwrite one of the keys you need to make sure the name including prefix is identical.

## Sourcing configuration from external files

Besides the ability to specify the configuration for `hull-vidispine-addon` it is also possible to provide it in parts via external files stored in your Helm chart. The reason for this is mainly to reduce the overall size and improve readability of the `values.yaml`. Hereby it is possible to mix dictionary entries from `values.yaml` definitions with those defined in external files as shown next. Technically two different methods are provided for integrating configuration content from external files with a different scope of application and technical implications.  

The first `installation.yaml merging` approach is suitable for providing larger configuration sections from external files, the external files content is merged at Helm chart rendering with that of the `values.yaml` to create the `installation.yaml` configuration. Hence the merged result of inline `values.yaml` and all files provided via this method will be viewable in the `installation.yaml` content of the `hull-install` ConfigMap. This is suitable for most cases where not too large files need to be managed such as UseCaseDefinitions or UseCaseConfigurations.

The second `installation.yaml reference` approach allows to place separate files into a dedicated folder of the parent's Helm Chart (`files/hull-vidispine-addon/installation/sources`) from which they are stored automatically into a ConfigMap which in turn is accessible for the `hull-install` and `hull-configure` job pods. Using the `readConfigFromFile` and `updateConfigValues` instructions available on the `entity` specification level the file contents can serve as the complete `config` content or can be mapped to JSON properties of the `config` field, and `getCustomScriptFromFile` can refer to a script among them. Use this approach for rather large files (licenses, workflow definitions, ...). To better organize the external files sourced via the `installation.yaml reference` approach you can optionally put the files into direct subfolders of `files/hull-vidispine-addon/installation/sources`. The subfolder names need to be exclusively alphabetical letters in lowercase or `-` (eg. `workflows`, `rules`, `extra-rules`, `ucds`, ...) and when refering to such a file with a `path` directive, prefix the filename with the subfolder name and a `/` (eg. `workflows/mygreatworkflow.bpmn`, `ucds/watchfolder_ingest.json`, ...). Note that the maximum number of subfolders currently usable is limited to 20.

When choosing either one approach, care needs to be taken to not overstep the maximum size of the Helm Charts versioned manifest secrets. For each release, Helm collects the contents of the `values.yaml`, all template files contents and all other files contained in the Helm Chart. The sum of this information must not exceed 1.5 MB of data, otherwise installation via Helm will fail. Note that the `installation.yaml merging` approach will not create additional ConfigMaps in your cluster, however it duplicates the external files data uncompresed into `values.yaml`. Using the `installation.yaml reference` approach the contents of the files imported only exists once in the overall manifest (as the source files contents) so it can be crucial for larger file contents to import them the second way to stay within the size limits. If the overall size of files in the `files/hull-vidispine-addon/installation/sources` starts exceeding the 1.5 mb mark start organizing them in subfolders, for each subfolder a new ConfigMap is created with 1.5 mb capacity.



### Details of the `installation.yaml merging` sourcing approach

Considering the following example structure within a `values.yaml` (omitting irrelevant parts with `...`):

```yaml
hull:
  config:
    general:
      data:
        installation:
          endpoints:
            20_authservice:
              subresources:
                10_clients:
                  entities:
                    entity1:
                      ...
                    entity2:
                      ...
                    entity3:
            30_configportal:
              subresources:
                20_usecasedefinitions:
                  entities:
                    large_entity1:
                      ...
                    large_entity2:
                      ...
                    large_entity3:
                     ...
                    third_party_endpoints: 
                     ...                  
```

Assume that there are three `10_clients` defined for authservice whose configuration makes up around maybe a 100 lines. And let the `20_usecasedefinitions` be significantly larger with several hundreds of lines per single definition with unminified JSON content for better readability.

One way of adding this data appropriately to the charts `installation` configuration could be to source all `10_clients` from one single `subresource` file and each `20_usecasedefinitions` from an individual `entity`file. 

To do so, create a `files` folder structure in your Helm chart like this:

```yaml
<root>
  Chart.yaml
  values.yaml
  ...  
  files
    hull-vidispine-addon
      installation
        endpoints
          20_authservice
            20_clients.yaml
          30_configportal
            30_usecasedefinition
              large_entity_1.yaml
              large_entity_2.yaml
              large_entity_3.yaml
              third_party_endpoints.yaml
```

and provide the content for the `.yaml` files under `files/hull-vidispine-addon/installation/endpoints`.

The crucial aspects of using this feature are:

- the files used for sourcing data must be stored beneath `files/hull-vidispine-addon/installation/endpoints`, otherwise they will not be detected and picked up
- if a complete file is to be provided for an `endpoint`/`subresource`/`entity` it must have the objects key as the filename, end with `.yaml` and be placed in the correct folder matching the tree structure:

  - endpoint:
    - store at `files/hull-vidispine-addon/installation/endpoints/<endpoint_key>.yaml`
    - example: `files/hull-vidispine-addon/installation/endpoints/20_authservice.yaml`
  - subresource:
    - store at `files/hull-vidispine-addon/installation/endpoints/<endpoint_key>/<subresource_key>.yaml`
    - example: `files/hull-vidispine-addon/installation/endpoints/20_authservice/20_clients.yaml`
  - entity:
    - store at `files/hull-vidispine-addon/installation/endpoints/<endpoint_key>/<subresource_key>/<entity_key>.yaml`
    - example: `files/hull-vidispine-addon/installation/endpoints/30_configportal/30_usecasedefinitions/third_party_endpoints.yaml`

When the `hull-vidispine-addon` detects the presence of files and folders matching the above specification, the found files contents are merged with the `installation` section within `values.yaml`.

To wrap up the example, the contents of 

`files/hull-vidispine-addon/installation/endpoints/20_authservice/20_clients.yaml` 

could for example be:

```yaml
_DEFAULTS_:
  register: true
  putUriExcludeIdentifier: true
  overwriteExisting: true
  config:
    requireClientSecret: false
    requireConsent: false
    allowRememberConsent: true
    allowAccessTokensViaBrowser: true
    allowOfflineAccess: true
    alwaysIncludeUserClaimsInIdToken: true
    identityTokenLifetime: 300
    accessTokenLifetime: 3600
    authorizationCodeLifetime: 300
    absoluteRefreshTokenLifetime: 2592000
    slidingRefreshTokenLifetime: 1296000
    refreshTokenUsage: 1
    updateAccessTokenClaimsOnRefresh: false
    refreshTokenExpiration: 1
    accessTokenType: 0
    includeJwtId: false
    alwaysSendClientClaims: true
    clientClaimsPrefix: ""
entities:
  camunda_broker_api:
    identifier: _HT*hull.config.specific.components.camunda-broker-api.auth.clientId
    config:
      clientName: Camunda Broker Client
      clientId: _HT*hull.config.specific.components.camunda-broker-api.auth.clientId
      clientSecrets:
        - description: Camunda Broker Client
          value: _HT*hull.config.specific.components.camunda-broker-api.auth.clientSecret
      allowedGrantTypes:
        - client_credentials
        - authorization_code
      allowedScopes:
        - api1
        - configportalscope
        - openid
        - profile
      claims:
        - value: CP_API_CONSUMER
          type: client_role
        - value: admin
          type: camunda_user
        - value: camunda-admin
          type: camunda_role
      redirectUris:
        _HULL_TRANSFORMATION_:
          NAME: hull.vidispine.addon.producturis
          APPENDS:
            - /signin-oidc
  camunda_deployment_api:
    identifier: _HT*hull.config.specific.components.camunda-deployment-api.auth.clientId
    config:
      clientName: Camunda Deployment Client
      clientId: _HT*hull.config.specific.components.camunda-deployment-api.auth.clientId
      clientSecrets:
        - description: Camunda Deployment Client
          value: _HT*hull.config.specific.components.camunda-deployment-api.auth.clientSecret
      allowedGrantTypes:
        - client_credentials
      allowedScopes:
        - api1
        - identityscope
        - configportalscope
      claims:
        - value: CP_API_CONSUMER
          type: client_role
        - value: admin
          type: camunda_user
        - value: camunda-admin
          type: camunda_role
  conditional_workflow_api:
    identifier: _HT*hull.config.specific.components.conditional-workflow-api.auth.clientId
    config:
      clientName: Conditional Workflow Service Client
      clientId: _HT*hull.config.specific.components.conditional-workflow-api.auth.clientId
      clientSecrets:
        - description: Conditional Workflow Service
          value: _HT*hull.config.specific.components.conditional-workflow-api.auth.clientSecret
      allowedGrantTypes:
        - client_credentials
        - authorization_code
      allowedScopes:
        - identityscope
        - configportalscope
        - openid
        - profile
        - api1
      claims:
        - value: CP_API_CONSUMER
          type: client_role
      redirectUris:
        _HULL_TRANSFORMATION_:
          NAME: hull.vidispine.addon.producturis
          APPENDS:
            - /signin-oidc
  ...
```
and the contents of:

`files/hull-vidispine-addon/installation/endpoints/20_authservice/20_clients/third_party_endpoints.yaml` 

may look like this:

```yaml
identifier: "ba6cd8b3-f2f2-49bc-af52-88c9c51ef752"
config:
  Guid: "ba6cd8b3-f2f2-49bc-af52-88c9c51ef752"
  UseCaseGroupOrderNo: 3
  UseCaseGroupName: "External Interfaces"
  OrderNo: 3
  ProductGuid:
  -  "1e5dde6f-8a54-4bf4-827e-cf898d2e0888"
  Json: |
    _HT!
      '{
        "Actions": [
          {
            "IsEnabled": true,
            "Name": "Edit",
            "OrderNo": 1,
            "TooltipMessage": "Edit this item",
            "Type": "edit"
          }
        ],
        "AllowMultipleConfig": false,
        "Fields": [
          {
            "DefaultConfigValue": 3000,
            "DisplayName": "Vidispine : Job Checking Interval",
            "IsEnvironmentDependent": false,
            "IsRequired": true,
            "Maximum": 60000,
            "Minimum": 3000,
            "Name": "PF_Vidispine_JobCheckingInterval",
            "Placeholder": "Enter the time between two iterations of checking a job status.",
            "TooltipMessage": "For jobs that are started in vidispine, this defines the time in milliseconds between two iterations of checking a job status.",
            "Type": "Number_Basic"
          },
          {
            "DefaultConfigValue": [
              {
                "EndpointType": "PF_PROXYURLPREFIX",
                "IsActive": true,
                "Label": "Proxy Url Prefix",
                "Name": "Proxy Url Prefix",
                "Password": null,
                "Url": "",
                "User": null
              }
            ],
            "DisplayName": "Proxy Url Prefix",
            "Input": [
              {
                "DefaultValue": "Proxy url Prefix",
                "DisplayName": "Name",
                "IsRequired": true,
                "Name": "Name",
                "Placeholder": "Enter Name of the proxy url endpoint",
                "TooltipMessage": "The name of the proxy url endpoint.",
                "Type": "String_Name"
              },
              {
                "DefaultValue": "",
                "DisplayName": "Endpoint URL",
                "IsRequired": true,
                "Name": "Url",
                "Pattern": "https?://.+",
                "Placeholder": "Enter the http uri for the proxy url prefix...",
                "TooltipMessage": "The endpoint uri of the proxy url prefix.",
                "Type": "String_Url"
              },
              {
                "DisplayName": "Credentials",
                "InputProperties": {
                  "Password": "Password",
                  "Username": "User"
                },
                "IsRequired": false,
                "Name": "user",
                "Type": "CustomInput_Credential"
              },
              {
                "DisplayName": "Status",
                "Name": "IsActive",
                "Type": "Toggle_Status"
              }
            ],
            "IsRequired": true,
            "Name": "PF_ProxyUrlPrefix_Endpoint",
            "SystemEndpoint_Type": "PF_PROXYURLPREFIX",
            "Type": "CustomInput_SystemEndpoint"
          },
          {
            "DefaultConfigValue": [
              {
                "EndpointType": "PF_RABBITMQ",
                "IsActive": true,
                "Label": "RabbitMQ Service",
                "Name": "RabbitMQ Service",
                "Password": "VPMS_Platform",
                "Url": "{{ (index . "$").Values.hull.config.general.data.endpoints.rabbitmq.uri.amq }}",
                "User": "VPMS_Platform"
              }
            ],
            "DisplayName": "RabbitMQ Service",
            "Input": [
              {
                "DefaultValue": "RabbitMQ Service",
                "DisplayName": "Name",
                "IsRequired": true,
                "Name": "Name",
                "Placeholder": "Enter Name of the RabbitMQ Service endpoint",
                "TooltipMessage": "The name of the RabbitMQ Service endpoint.",
                "Type": "String_Name"
              },
              {
                "DefaultValue": "{{ (index . "$").Values.hull.config.general.data.endpoints.rabbitmq.uri.amq }}",
                "DisplayName": "Endpoint URL",
                "IsRequired": true,
                "Name": "Url",
                "Pattern": "https?://.+",
                "Placeholder": "Enter the http uri for the RabbitMQ Service...",
                "TooltipMessage": "The endpoint uri of the RabbitMQ Service (Changes take effect after respective services restarted).",
                "Type": "String_Url"
              },
              {
                "DisplayName": "Credentials",
                "InputProperties": {
                  "Password": "Password",
                  "Username": "User"
                },
                "IsRequired": true,
                "Name": "user",
                "Type": "CustomInput_Credential"
              },
              {
                "DisplayName": "Status",
                "Name": "IsActive",
                "Type": "Toggle_Status"
              }
            ],
            "IsRequired": true,
            "Name": "PF_RabbitMQ_Endpoint",
            "SystemEndpoint_Type": "PF_RABBITMQ",
            "Type": "CustomInput_SystemEndpoint"
          },
          {
            "DefaultConfigValue": [
              {
                "EndpointType": "PF_ELASTICSEARCH",
                "IsActive": true,
                "Label": "ElasticSearch Service",
                "Name": "ElasticSearch Service",
                "Password": null,
                "Url": "{{ (index . "$").Values.hull.config.general.data.endpoints.opensearch.uri.api }}",
                "User": null
              }
            ],
            "DisplayName": "ElasticSearch Service",
            "Input": [
              {
                "DefaultValue": "ElasticSearch Service",
                "DisplayName": "Name",
                "IsRequired": true,
                "Name": "Name",
                "Placeholder": "Enter Name of the ElasticSearch Service endpoint",
                "TooltipMessage": "The name of the ElasticSearch Service endpoint.",
                "Type": "String_Name"
              },
              {
                "DefaultValue": "{{ (index . "$").Values.hull.config.general.data.endpoints.opensearch.uri.api }}",
                "DisplayName": "Endpoint URL",
                "IsRequired": true,
                "Name": "Url",
                "Pattern": "https?://.+",
                "Placeholder": "Enter the http uri for the ElasticSearch Service...",
                "TooltipMessage": "The endpoint uri of the ElasticSearch Service.",
                "Type": "String_Url"
              },
              {
                "DisplayName": "Credentials",
                "InputProperties": {
                  "Password": "Password",
                  "Username": "User"
                },
                "IsRequired": false,
                "Name": "user",
                "Type": "CustomInput_Credential"
              },
              {
                "DisplayName": "Status",
                "Name": "IsActive",
                "Type": "Toggle_Status"
              }
            ],
            "IsRequired": true,
            "Name": "PF_ElasticSearch_Endpoint",
            "SystemEndpoint_Type": "PF_ELASTICSEARCH",
            "Type": "CustomInput_SystemEndpoint"
          },
          {
            "DefaultConfigValue": [
              {
                "EndpointType": "PF_BPMN_ENGINE",
                "IsActive": true,
                "Label": "Camunda Default",
                "Name": "Camunda Default",
                "Password": "demo",
                "Url": "{{ (index . "$").Values.hull.config.general.data.endpoints.camunda.uri.api }}",
                "User": "demo"
              }
            ],
            "DisplayName": "Camunda BPMN Engine",
            "Input": [
              {
                "DefaultValue": "Camunda BPMN Engine",
                "DisplayName": "Name",
                "IsRequired": true,
                "Name": "Name",
                "Placeholder": "Enter Name of the Camunda API endpoint...",
                "TooltipMessage": "The endpoint of the Camunda BPMN engine.",
                "Type": "String_Name"
              },
              {
                "DefaultValue": "{{ (index . "$").Values.hull.config.general.data.endpoints.camunda.uri.api }}",
                "DisplayName": "Endpoint URL",
                "IsRequired": true,
                "Name": "Url",
                "Pattern": "https?://.+",
                "Placeholder": "Enter the Camunda BPMN Engine endpoint...",
                "TooltipMessage": "The endpoint uri of the Camunda BPMN Engine.",
                "Type": "String_Url"
              },
              {
                "DisplayName": "Credentials",
                "InputProperties": {
                  "Password": "Password",
                  "Username": "User"
                },
                "IsRequired": false,
                "Name": "user",
                "Type": "CustomInput_Credential"
              },
              {
                "DisplayName": "Status",
                "Name": "IsActive",
                "Type": "Toggle_Status"
              }
            ],
            "IsRequired": true,
            "Name": "PF_CamundaBpmnEngine_Endpoint",
            "SystemEndpoint_Type": "PF_BPMN_ENGINE",
            "Type": "CustomInput_SystemEndpoint"
          },
          {
            "DefaultConfigValue": [
              {
                "EndpointType": "PF_DMN_ENGINE",
                "IsActive": true,
                "Label": "Camunda Default",
                "Name": "Camunda Default",
                "Password": "demo",
                "Url": "{{ (index . "$").Values.hull.config.general.data.endpoints.opensearch.uri.api }}",
                "User": "demo"
              }
            ],
            "DisplayName": "Camunda DMN Engine",
            "Input": [
              {
                "DefaultValue": "Camunda DMN Engine",
                "DisplayName": "Name",
                "IsRequired": true,
                "Name": "Name",
                "Placeholder": "Enter Name of the Camunda API",
                "TooltipMessage": "Enter Name of the Camunda API",
                "Type": "String_Name"
              },
              {
                "DefaultValue": "{{ (index . "$").Values.hull.config.general.data.endpoints.opensearch.uri.api }}",
                "DisplayName": "Endpoint URL",
                "IsRequired": true,
                "Name": "Url",
                "Pattern": "https?://.+",
                "Placeholder": "Enter the Camunda DMN Engine endpoint...",
                "TooltipMessage": "The endpoint uri of the Camunda DMN Engine.",
                "Type": "String_Url"
              },
              {
                "DisplayName": "Credentials",
                "InputProperties": {
                  "Password": "Password",
                  "Username": "User"
                },
                "IsRequired": false,
                "Name": "user",
                "Type": "CustomInput_Credential"
              },
              {
                "DisplayName": "Status",
                "Name": "IsActive",
                "Type": "Toggle_Status"
              }
            ],
            "IsRequired": true,
            "Name": "PF_CamundaDmnEngine_Endpoint",
            "SystemEndpoint_Type": "PF_DMN_ENGINE",
            "Type": "CustomInput_SystemEndpoint"
          }
        ],
        "HasDefaultConfig": true,
        "Overview": {
          "AllowToggleView": false,
          "Columns": [],
          "View": "detailed"
        }
      }'
```

### Details of the `installation.yaml referencing` sourcing approach

To work with this approach, simply put your files you want to access during installation in the `files/hull-vidispine-addon/installation/sources` folder.

Then when accessing them, you can resort to `updateValues` or `readConfigFromFile` to include the file contents in your entities `config`. There are three basic ways available to use this feature:
- use `readConfigFromFile` and provide the file name as a value to set the value of `config` to the files content.
- use `updateConfigValues` and provide no `key` on the dictionary entries to map the whole file contents to a top-level JSON key in the `config`. The `config` here is standard JSON and may have more keys defined directly under `config` and the file contents are merged to the specified target keys, see license example following.
- use `updateValues` and provide a `key` on the dictionary entries to map values from keys in the JSON file contents to a top-level JSON key in the `config`. This necessitates that the imported file is a valid JSON file, otherwise the mapping does not work. See license example below where from the source `license.json` file the keys `license` and `version` are mapped to their counterparts in the `config` respectively.


```yaml
60_productcomponents:
  _DEFAULTS_:
    putUriExcludeIdentifier: false
    register: true
    remove: false
  apiPath: v2/ProductComponent
  identifierQueryParam: Name
  typeDescription: ProductComponent
  entities:
    license:
      identifier: 7a9daa5f-3eee-0897-7677-f92c73d55781
      config:
        name: Platform.CoreServices
        guid: 7a9daa5f-3eee-0897-7677-f92c73d55781
        productGuid: 1e5dde6f-8a54-4bf4-827e-cf898d2e0888
        version:
        license:
      register: true
      overwriteExisting: true
      updateValues:
        license:
          path: license.json
          key: license
        version:
          path: license.json
          key: version
```

## The `library` functions

The library functions in `/templates/_library.tpl` are especially provided to allow minimal effort Helm Chart creation for recurring configuration scenarios of Vidispine products. Some of the methods rely heavily on preconditions which must be met so that they can be used effectively.

The following functions are defined:

### hull.vidispine.addon.library.safeGetString

Parameters:

_DICTIONARY_: A dictionary to traverse

_KEY_: The key in dot-notation within _DICTIONARY_whose value should be retrieved and converted to a string

Usage:

Simple function to retrieve a value for a key provided in dot-notation from a given dictionary. 
If the key exists and it's value is neither a dictionary, array or null it is converted to string and returned. In all other cases the nothing/empty string is returned.

Example:

For _DICTIONARY_ `$letters` with:

```
a: 
  b:
    c:
      d: helloD
  e:
    f:
       g: helloG    
```

the result will be for _KEY_:

- `a.b.c.d` --> "helloD"
- `a.b.c.c` --> ""
- `a.e.f` --> ""
- `a.e.f.g` --> "helloG"
- `a.e.f.h` --> ""

### hull.vidispine.addon.library.get.endpoint.uri.exists

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_KEY_: The key denoting the endpoint which may contain the 

_URI_ (works but obsolete, use _ENDPOINT_ instead)

_ENDPOINT_: The key denoting the endpoint which may contain the _URI_

_URI_: The particular uri to get

Usage:

This function works with `hull.config.general.data.endpoints` section to return whether a particular URI is defined for a given endpoint named with _ENDPOINT_. The function furthermore checks for whether the _URI_ is defined with a suffix of `Internal` or without it, if at least one of these _URI_'s is defined and has a value, literal string `true` is returned, if not literal string `false`.

Example:

For `hull.config.general.data.endpoints`:

```
endpoints:
  vidicore:
    auth:
      basic:
        adminPassword: admin
        adminUsername: admin
    uri:
      api: https://prept1-vidiflow.s4m.de/API
      apiInternal: http://vidicore-vidicore.preptest1:31060/API
      apinoauthInternal: http://vidicore-vidicore.preptest1:31060/APInoauth
      logReport: http://vidicore-vidicore.preptest1:31060/LogReport
```

the following _ENDPOINT_ and _URI_ combinations yield:

- _ENDPOINT_="vidicore" _URI_="api" --> "true"
- _ENDPOINT_="vidicore" _URI_="apinoauth" --> "true"
- _ENDPOINT_="vidicore" _URI_="logReport" --> "true"
- _ENDPOINT_="vidicore" _URI_="crashReport" --> "false"
- _ENDPOINT_="vidividividi" _URI_="api" --> "false"

### hull.vidispine.addon.library.get.endpoint.uri.info

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_ENDPOINT_: The key denoting the endpoint which may contain the _URI_

_URI_: The particular uri to get

_IGNORE_INTERNAL_: Ignore any endpoint with name of _URI_ and suffix `Internal`

_INFO_: The kind of information to get. Allowed values: uri|host|hostname|netloc|path|scheme|port|base

Usage:

This function works with `hull.config.general.data.endpoints` section to return a particular aspect of an _URI_ which is defined for a given endpoint named with _ENDPOINT_. The function furthermore checks for whether the _URI_ is defined with a suffix of `Internal` or without it. If an `Internal` suffixes _URI_ exists it has precedence over an _URI_ without the suffix for the evaluation of _INFO_, however if the _IGNORE_EXTERNAL_ parameter is set to true any endpoint with an `Internal` suffix is explicitly ignored.

Allowed values for _INFO_:
- `uri`: return the complete URI as it is configured
- `host` or `hostname`: return the hostname (excluding port) of the URI
- `netloc`: return the hostname (with port if defined) of the URI
- `path`: returns the relative path of the URI
- `scheme`: return the scheme of the URI
- `port`: return the port of the URI. If not explicitly set returns 80 for scheme 'http' and 443 for scheme 'https'
- `base`: return the scheme plus hostname and port (excluding any subpaths). If the port was derived by schema (80 for 'http' and 443 for 'https') it is omitted from the returned `base` value


Example:

For `hull.config.general.data.endpoints`:

```
endpoints:
  vidicore:
    auth:
      basic:
        adminPassword: admin
        adminUsername: admin
    uri:
      api: https://prept1-vidiflow.s4m.de/API
      apiInternal: http://vidicore-vidicore.preptest1:31060/API
      apinoauthInternal: http://vidicore-vidicore.preptest1:31060/APInoauth
      logReport: http://vidicore-vidicore.preptest1:31060/LogReport
```

the following _ENDPOINT_ and _URI_ combinations yield:

- _ENDPOINT_="vidicore" _URI_="api" _INFO_="uri" --> "http://vidicore-vidicore.preptest1:31060/API"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="host" --> "vidicore-vidicore.preptest1"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="hostname" --> "vidicore-vidicore.preptest1"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="netloc" --> "vidicore-vidicore.preptest1:31060"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="path" --> "/API"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="scheme" --> "http"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="port" --> "31060"
- _ENDPOINT_="vidicore" _URI_="api" _INFO_="base" --> "http://vidicore-vidicore.preptest1:31060"
- _ENDPOINT_="vidicore" _URI_="crashReport" _INFO_="uri" --> ""
- _ENDPOINT_="vidividividi" _URI_="api" _INFO_="uri" --> ""

### hull.vidispine.addon.library.get.endpoint.key

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_TYPE_: The type of the endpoint to get the concrete specificaton of. Allowed values: database|index

Usage:

This function queries for a given endpoint _TYPE_ and returns the best-matching result. 

For _TYPE_ `database`, the value `postgres` is returned if an `endpoint` value that is not empty exists for the `postgres` endpoint.  If an `endpoint` value that is not empty exists for the `mssql` endpoint otherwise, the value `mssql` is returned. If neither exists, endpoints are searched which have a `application` field in endpoints dictionary which matches `postgres` (prefered). If no `application: postgres` endpoint is found a `application: mssql` is selected. If also nothing is found for _TYPE_ `database`, an empty string is returned.

For _TYPE_ `index`, `opensearch` is returned if either the URI `api` or `apiInternal` is defined for an endpoint `opensearch`.

For any other _TYPE_ than `database` or `index`, the value of _TYPE_ is returned under the assumption that an _ENDPOINT_ which needs no resolving was passed as argument.

### hull.vidispine.addon.library.get.endpoint.application

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_TYPE_: The type of the endpoint to get the concrete specificaton of. Can be missing if _ENDPOINT_ is set. Allowed values: database|messagebus|index

_ENDPOINT_: The explicit key of the entry in `endpoints`. Can be omitted if _TYPE_ is set. 

Usage:

For a given _TYPE_, the best-fit for an _ENDPOINT_ is determined with `hull.vidispine.addon.library.get.endpoint.key` function (see above).However any provided _ENDPOINT_ is used directly if this parameter is set. This sets the _ENDPOINT_ for querying it's the 'application'. 

An application is a concrete form of a _TYPE_. The following applications are defined for these _TYPE_'s:
- for _TYPE_ `database`:
  - `postgres`
  - `mssql`
- for _TYPE_ `messagebus`:
  - `rabbitmq`
  - `activemq`
- for _TYPE_ `index`:
  - `opensearch`

For the fixed set of _ENDPOINT_ keys above the application is identical to the _ENDPOINT_ key. So if _ENDPOINT_ is `postgres`, `mssql`, `opensearch`, `rabbitmq` or `activemq` or one value from the list was derived from _TYPE_, the _ENDPOINT_ value itself is returned. 

For any other _ENDPOINT_ it is checked wheter there exists an `application` key in the dictionary of _ENTRYPOINT_ and if so this value is returned. This allows to add additional application-specific _ENDPOINTS_ if there is need to have more than the application-named _ENDPOINT_ for an application such as a Postgres Database Host. 

If none of the above holds, an empty string is returned.

Example:

For `hull.config.general.data.endpoints`:

```
endpoints:
  postgres:
    uri:
      address: mypostgresdatabase, 3324
  camundadatabase:
    uri:
      address: camundadatabaseserver, 3421
    application: postgres
  vidicore:
    auth:
      basic:
        adminPassword: admin
        adminUsername: admin
    uri:
      api: https://prept1-vidiflow.s4m.de/API
      apiInternal: http://vidicore-vidicore.preptest1:31060/API
      apinoauthInternal: http://vidicore-vidicore.preptest1:31060/APInoauth
      logReport: http://vidicore-vidicore.preptest1:31060/LogReport
```

the following _TYPE_ and _ENDPOINT_ combinations yield:

- _TYPE_="database" --> "postgres"
- _ENDPOINT_="camundadatabase" --> "postgres"
- _TYPE_="database" _ENDPOINT_="camundadatabase" --> "postgres"
- _TYPE_="index" --> ""
- _ENDPOINT_="vidicore" --> ""

### hull.vidispine.addon.library.get.endpoint.info

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_INFO_: The kind of information to get. Allowed values: host|hostname|port|usernamesPostfix|connectionString|vhost

_TYPE_: The type of the endpoint to get the concrete specificaton of. Allowed values: database|messagebus|index. Required field when _ENDPOINT_ is not set in which case a best-effort lookup is performed.

_ENDPOINT_: The explicit key of the entry in `endpoints`. Can be omitted if _TYPE_ is set. 

_COMPONENT_: The `component` from `hull.config.specific.components` which may be required in calulation of the returned value. Needed for some _INFO_ queries. 

Usage:

This function returns special values which are calculated on the fly from the given endpoints. The _ENDPOINT_ may be explicitly supplied as an argument or the concrete endpoint is inferred by _TYPE_. 

For _TYPE_ `database`, the endpoint selection is done by the above function `hull.vidispine.addon.library.get.endpoint.key`. Then the following rules apply:
- _INFO="host" or _INFO="hostname" in combination with _TYPE_="database" returns the selected database `adresss`'s host without port
- _INFO="port" in combination with _TYPE_="database" returns the selected database `address`'s port. Can be contained in the `address` and returned as defined or if not returns defaults (1433 for `mssql` and 4532 for `postgres`)
- `usernamesPostfix` in combination with _TYPE_="database" returns the value of the database endpoints `auth.basic.usernamesPostfix` if defined or empty string if not
- `connectionString` in combination with _TYPE_="database" returns the calculated value of the database connectionString as used by e.g. VidiFlow agents. Requires a _COMPONENT_ to be selected containing a `database.username` and `database.password` to embedd into the connectionString returned.

For _TYPE_ `messagebus`, an existing endpoint named `rabbitmq` is preferred over an endpoint `activemq`. Then the following rules apply:
- `connectionString` in combination with _TYPE_="messagebus" returns the calculated value of the RabbitMQ connectionString as used by e.g. VidiFlow agents. This connectionString includes "username:password@" infix opposed to the `amq`/`amqInternal` URIs that don't contain credentials. Requires that an endpoint for `rabbitmq` and an `amq`/`amqInternal` URI is defined as well as `rabbitmq.auth.basic.username` and `rabbitmq.auth.basic.password`.
- `vhost` in combination with _TYPE_="messagebus" returns the vhost of the RabbitMQ connectionString. Requires that an endpoint for `rabbitmq` and an `amq`/`amqInternal` URI is defined.

### hull.vidispine.addon.library.auth.secret.data

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_EDNPOINTS_: The endpoints for which `auth` data is to be included as a comma-separated list. Can be either resolvable types (`database` and `index`) or an exact key name found in the endpoints. If omitted, all endpoints that are configured for the chart will be considered and their `auth` data is added to the secret.

Usage:

The purpose of this function is to create the data section for a unique secret named `auth` for the Helm Chart which contains all relevant sensitive data that is general and not specific to a particular component (so excluding components database credentials etc). However the exception is that all OAuth relevant clientIds and clientSecrets are added as well (so that hull-install can use them if needed). For storing each components other sensitive data (database connection) exists a dedicated secret named same as the component.

The `auth` secret contains:
1. all key-value pairs which are defined in an `auth` subkey of an endpoint which is in the list of _ENDPOINTS_ or all endpoints if _ENDPOINTS_ is omitted. The script iterates all endpoints and if the have an `auth` subkey the data is added to the secret by creating an uppercase secret data key name unique to the key-value pair. The secret data key name creation follows this rule: `AUTH_<ENDPOINT>_<AUTHKIND>_<AUTHKEY` where the <ENDPOINT> is either `database`, `index` or a concrete endpoints name, the <AUTHKIND> is the subkey of `auth` (`basic` or `token`) and <AUTHKEY> is the actual key. 
2. all `clientId` and `clientSecret` values defined for all components in the form `CLIENT_<COMPONENT>_ID` and `CLIENT_<COMPONENT>_SECRET`.
3. authservice specific OAuth clients for compatibility and direct usage within the hull-install job. For this - if defined - the values for `endpoints.authservice.auth.token.installationClientId` and `endpoints.authservice.auth.token.installationClientSecret` are stored as keys `CLIENT_AUTHSERVICE_INSTALLATION_ID` and `CLIENT_AUTHSERVICE_INSTALLATION_SECRET` respectively.
4. configportal specific OAuth clients for compatibility and direct usage within the hull-install job. For this - if defined - the values for `endpoints.configportal.auth.token.installationClientId` and `endpoints.authservice.auth.token.installationClientSecret` are stored as keys `CLIENT_CONFIGPORTAL_INSTALLATION_ID` and `CLIENT_CONFIGPORTAL_INSTALLATION_SECRET` respectively.

### hull.vidispine.addon.library.component.secret.data

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_COMPONENT_: The component to create the secret data for

Usage:

With calling this function the data section for a component specific secret is created. The secret contains automatically the following data keys and contents:
1. First it traverses the _COMPONENT_ in `hull.config.specific.components` and adds all `mounts.secret`'s contents defined to the volume. It also adds all Secrets defined as physical files which are stored under the `files/_COMPONENT_/mounts/secret` folders. Lastly, any file defined in `files/common/mounts/secret` is added in case a file key of the same name is not yet defined in the secret.
2. Database connection information is added from the components `database` specification if it exists. The keys `AUTH_BASIC_DATABASE_NAME`, `AUTH_BASIC_DATABASE_USERNAME` and `AUTH_BASIC_DATABASE_PASSWORD` are added with their defined values. Furthermore a key `database-connectionString` is added which contains a ready to use database connectionString including above credential data, alternatively if the components `database` specification contains a full fledged connection string as `connectionString` key it will insert this value and not compose a connection string dynamically. Another option is to add an field `endpoint` holding the name of an existing `hull.config.general.data.endpoints` key in which case the database endpoint information used in the composition of the `database-connectionString` is used from this endpoint. Note that in this case the referenced _ENDPOINT_ must also contain an `application` key which has a value of either `postgres` or `mssql` since the database type is important in creation of connection strings. 
3. If an `amq` or `amqInternal` endpoint is specified, the key `rabbitmq-connectionString` is added and the RabbitMQ connectionstring is assembled as its value

### hull.vidispine.addon.library.component.configmap.data

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_COMPONENT_: The component to create the ConfigMap data for

Usage:

To add all defined ConfigMaps for a _COMPONENT_, this function traverses the _COMPONENT_ in `hull.config.specific.components` and adds all `mounts.configmap`'s contents defined to the volume. It also adds all ConfigMaps defined as physical files which are stored under the `files/_COMPONENT_/mounts/configmap` folders. Lastly, any file defined in `files/common/mounts/configmap` is added in case a file key of the same name is not yet defined in the configmap.

### hull.vidispine.addon.library.component.ingress.rules

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_COMPONENTS_: The `component`s from `hull.config.specific.components` as a comma-separated list. The input values need to be lowercase seperated with '-' (kebapcase) and are converted to the URI keys by making them camelCase. It is possible to specify the `backend.service.port.name` for individual components by appending a `=<PORTNAME>` on an entry. 

_ENDPOINT_: The endpoint for which the URIs created from _COMPONENTS_ are all defined

_PORTNAME_: The name of the port that is targeted, defaults to "http" if not set

_SERVICENAME_: The name of the service that is targeted

_PATHTYPE_: The pathType value of field, defaults to `ImplementationSpecific` if not provided

_STATIC_SERVICENAME_: Set `staticName` on service name accordingly, default is false

_SERVICENAMES_PREFIX_: Optional prefix for all `backend.service.names`. May be used when the services matching the endpoint names all share a common prefix which is not used in the _COMPONENTS_ name. Only applies when _SERVICENAME_ is not used.

Usage:

With this function it is possible to render ingress rules based on minimal input. Given that one or more URIs are given in kebap-case notation as _COMPONENTS_, and they are specified under the given _ENDPOINT_ in `hull.config.general.data.endpoints`, for each of them an ingress rule is created with the ingress host set to the hostname contained in the resolved _COMPONENT_ URI. 

Per ingress rule the _COMPONENT_ value is converted to camel-case (eg. `log-report` becomes `logReport`) and the corresponding uri entry under the _ENDPOINT_ is looked up. This provides the ingress rules `path`. 

The `backend` service is by default set to the _COMPONENT_ value so for example given _COMPONENT_ `log-report` and _ENDPOINT_ `vidicore`, the `vidicore.uri.logReport` rule has `backend.service.name: log-report`. In this case there exists the option to use a _SERVICENAMES_PREFIX_ which allows to map _COMPONENTS_ to services with a shared prefix. To provide an example for this, consider _SERVICENAMES_PREFIX_ is `configportal-` and _COMPONENTS_ is `api,ui,notification`, the respective `backend.service.names` become `configportal-api`, `configportal-ui` and `configportal-notification`.

An alternative way to setup the ingress is to provide a _SERVICENAME_ in which case all _COMPONENTS_ will map to this single `backend.service.name` instead of mapping to per _COMPONENT_ converted names.

For all rules it is possible to define whether the `backend.service.name` is static or not using _STATIC_SERVICENAME_. Also you may set the _PATHTYPE_ for all rules, the default is `ImplementationSpecific`.

Each _COMPONENT_ entry may have an optional `=<PORT-NAME>` suffix stating the name of that components `backend.service.port.name`. This is independent of whether a single _SERVICENAME_ was provided or individual _COMPONENT_ based `backend.service.name`'s are used.



Note that for ingresses, only set URIs that exclude the `Internal` suffix are considered because ingresses deal with traffic incoming to the cluster.

Example:

Given `hull.config.general.data.endpoints`:

```
endpoints:
  vidicore:
    auth:
      basic:
        adminPassword: admin
        adminUsername: admin
    uri:
      api: https://prept1-vidiflow.s4m.de/API
      apiInternal: http://vidicore-vidicore.preptest1:31060/API
      apinoauthInternal: http://vidicore-vidicore.preptest1:31060/APInoauth
      logReport: http://vidicore-vidicore.preptest1:31060/LogReport
```

and _COMPONENTS_="api,log-report=http-special-port", _ENDPOINT_="vidicore", _SERVICENAME_="vidicore" this creates two ingress rules where host is 'prept1-vidiflow.s4m.de' and the targeted service/port is vidicore/http for the `api`. The `logReport`'s port name is overwritten as `http-special-port`. The paths are different with '/API' and '/LogReport'.

### hull.vidispine.addon.library.component.job.database

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_COMPONENT_: The `component` to create a database job for

_TYPE_: The type of Job. Allowed values: create|reset

_SERVICEACCOUNTNAME_: The name of the ServiceAccount for the job. Defaults to `<RELEASE-PREFIX>-COMPONENT-TYPE-db` where <RELEASE-PREFIX> is determined by the HULL charts settings of `Chart.Name`, `Release.Name` and `fullNameOverride`.

_CREATE_SCRIPT_CONFIGMAP: Name of an existing ConfigMap which contains a custom `create-database.sh` script. Only if set to a non-empty ConfigMap name a custom 'create-database.sh'script is executed from the ConfigMap, otherwise the built-in script is executed for _TYPE_ `create`

Usage:

This function full renders job objects that either create or reset a database defined for _COMPONENT_. The container used for these database operations is found in the `hull.config.specific.images.dbTools.repository` field (default is 'vpms/dbtools') and the tag to use is given in the `hull.config.specific.images.dbTools.tag` field (default "1.9-1"). In order to work correctly, the following environment variables are provided to each 'vpms/dbtools' instance executed:
- DBHOST: retrieved from the database endpoints (`postgres` or `mssql`) `uri.address` field. Alternatively if the _COMPONENT_ specifies a `database.endpoint` entry the `host` is retrieved for this explicit _ENDPOINT_ instead
- DBPORT: retrieved from the database endpoints (`postgres` or `mssql`) `uri.address` field. Alternatively if the _COMPONENT_ specifies a `database.endpoint` entry the `port` is retrieved for this explicit _ENDPOINT_ instead
- DBTYPE: `postgres` or `mssql`, determined by `hull.vidispine.addon.library.get.endpoint.application` function
- DBADMINUSER: retrieved from key AUTH_BASIC_DATABASE_ADMINUSERNAME from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- DBUSERPOSTFIX: retrieved from key AUTH_BASIC_DATABASE_USERNAMESPOSTFIX from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- DBADMINPASSWORD: retrieved from key AUTH_BASIC_DATABASE_ADMINPASSWORD from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- DBNAME: retrieved from key AUTH_BASIC_DATABASE_NAME from _COMPONENT_ secret (see 'hull.vidispine.addon.library.component.secret.data')
- DBUSER: retrieved from key AUTH_BASIC_DATABASE_USERNAME from _COMPONENT_ secret (see 'hull.vidispine.addon.library.component.secret.data')
- DBPASSWORD: retrieved from key AUTH_BASIC_DATABASE_PASSWORD from _COMPONENT_ secret (see 'hull.vidispine.addon.library.component.secret.data')

For _TYPE_=create the following is happening:
1. Check if database server can be reached
2. Verify the database with name DBNAME is accessible for DBUSER. If DBADMINUSER and DBADMINPASSWORD is given, the DBNAME and DBUSER are created in the database so that database with name DBNAME is also accessible for DBUSER. If no DBADMINUSER and DBADMINPASSWORD is given, only successful access for DBUSER to DBNAME is checked.

_Note_: When CUSTOM_SCRIPT_CONFIGMAP is set this overwrites the above step 2. 
 
For _TYPE_=delete the following is happening:
1. Check if database server can be reached
2. Reset the database with DBNAME.

### hull.vidispine.addon.library.component.pod.volumes

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_COMPONENT_: The `component` to create a volume section for
need to be lowercase seperated with '-' (kebapcase) and are converted to the URI keys by making them camelCase.

_HASH_CONFIGMAP_: Determines whether the `hashsumAnnotation` key is set on the ConfigMap volume if it is being created. This does not apply to the additional _CONFIGMAPS_, only to the one created if the component has at least one ConfigMap element. Defaults to true.

_HASH_SECRET_: Determines whether the `hashsumAnnotation` key is set on the Secret volume if it is being created. This does not apply to the additional _SECRETS_, only to the one created if the component has at least one Secret element. Defaults to true.

_SECRETS_: The additional Secrets to add to the volumes as comma-seperated list

_CONFIGMAPS_: The additional configMap volumes to add to the volumes as comma-seperated list

_EMPTYDIRS_: The additional emptyDir volumes to add to the volumes as comma-seperated list

_PVCS_:  The additional persistentVolumeClaim volumes to add to the volumes as comma-seperated list

Usage:

This function renders a pods volumes section based on the arguments and rest of the charts configuration:
First it traverses the _COMPONENT_ in `hull.config.specific.components` and adds a `secretRef` volume named `secret` if:
- any secret exists at `hull.config.specific.components.common.mounts.secret`
- any secret exists at `hull.config.specific.components._COMPONENT_.mounts.secret`
- any file exists at path `files/common/mounts/secret`
- any file exists at path `files/_COMPONENT_/mounts/secret`
This works in conjunction with 'hull.vidispine.addon.library.component.secret.data' which adds the content from all above mentioned sources to a secret which can be used as a volume `secret` then due to this function.
The same procedure is applied to the `configmap` case where a `configMapRef` volume named `configmap` is only added in case:
- any configmap exists at `hull.config.specific.components.common.mounts.configmap`
- any configmap exists at `hull.config.specific.components._COMPONENT_.mounts.configmap`
- any file exists at path `files/common/mounts/configmap`
- any file exists at path `files/_COMPONENT_/mounts/configmap`
When accessing the collected data you can refer to the _COMPONENT_'s `configmap` volume.

Furthermore it is possible to specify arbitrary `volume`'s under a _COMPONENT_'s `extraVolumes` property, these are also added to the pods `volume` section. This grants maximum freedom to add system-specific `volume`'s to the pod. 

Finally it adds all additional secret's, configMap's, emptyDir's and persistentVolumeClaim's static reference names provided as additional arguments _SECRETS_, _CONFIGMAPS_, _EMPTYDIRS_ and _PVCS_ where the name of the reference is the full object name which is to be included unless you prefix `_HT^` to the name to make it `staticName: false`.

### hull.vidispine.addon.library.component.pod.env

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_COMPONENT_: The `component` to create an env section for

_FROM_SECRETS_: Optionally define addtional env vars from secrets keys

_FROM_CONFIGMAPS_: Optionally define additional env vars from ConfigMap keys

Usage:

This function renders the `env` section of a pod in a standardized form that is used by VidiFlow agents mostly. Each VidiFlow agent expects a standard number of environment variables to work as demanded, those are always:
- DBUSERPOSTFIX: retrieved from key AUTH_BASIC_DATABASE_USERNAMESPOSTFIX from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- DBADMINUSER: retrieved from key AUTH_BASIC_DATABASE_ADMINUSERNAME from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- DBADMINPASSWORD: retrieved from key AUTH_BASIC_DATABASE_ADMINPASSWORD from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')

Additional env vars are added if preconditions are met:
- if an _TYPE_ 'index' endpoint is configured(see hull.vidispine.addon.library.get.endpoint.key):
  - ELASTICSEARCH__USERNAME: retrieved from key AUTH_BASIC_INDEX_USERNAME from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
  - ELASTICSEARCH__PASSWORD: retrieved from key AUTH_BASIC_INDEX_PASSWORD from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- if for the _COMPONENT_ the `auth` block exists with `clientId` and `clientSecret`:
  - CLIENTSECRET__CLIENTID: retrieved from key CLIENT_<_COMPONENT_>_ID from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
  - CLIENTSECRET__CLIENTSECRET: retrieved from key CLIENT_<_COMPONENT_>_SECRET from _COMPONENT_-auth secret (see 'hull.vidispine.addon.library.auth.secret.data')
- if for the _COMPONENT_ the `database` block exists:
  - CONNECTIONSTRINGS__<database.connectionStringEnvVarSuffix>: retrieved from key database-connectionString from _COMPONENT_ secret (see 'hull.vidispine.addon.library.component.secret.data')
- if an `amq` or `amqInternal` endpoint is defined for endpoint `rabbitmq`:
  - ENDPOINTS__RABBITMQCONNECTIONSTRING: retrieved from key rabbitmq-connectionString from _COMPONENT_ secret (see 'hull.vidispine.addon.library.component.secret.data')

Additional env vars can be generated from Secret or ConfigMap keys by populating the `FROM_SECRETS` and `FROM_CONFIGMAPS` parameters respectively. Multiple entries are allowed per parameter and need to be separated with `,`. Each individual entry consists of multiple values which are delimited by `=` signs. 

At least three ordered values must be provided:
1. the env var name
2. the secret name (by default resolved to a dynamic name)
3. the key name in the secret from which to get the value that is mapped
Additional values may be optionally provided but can be left out:
4. the `staticName` setting which modifies the secret name value, either `true` or `false` (default is false)
5. the `optional` setting value, either `true` or `false`



### hull.vidispine.addon.library.secret.name.vidispine.admin.user

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_SUFFIX_: The suffix attached to the `<SYSTEM_NAME>`. Defaults to `vidispine-admin-user`

Usage:

Call this method to retrieve the standardized name of the secret holding the vidispine service account holding admin credentials. This is usually `<SYSTEM_NAME>-vidispine-admin-user` (where `<SYSTEM_NAME>` is the brief technical string denoting the system) and is supposed to exist in the current namespace due to beiong reflected by the `reflector` application.



### hull.vidispine.addon.library.secret.data.lookup.key

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_SECRET_NAME_: The suffix attached to the `<SYSTEM_NAME>`. Defaults to `vidispine-admin-user`

_KEY_NAME_: The key to lookup in the secrets `data`

Usage:

Performs `lookup` Helm templating command to lookup a secret in the current namespace by its _SECRET_NAME_. If lookup was succesful, the `data` in the secret is accessed and the base64 decoded value of _KEY_NAME_ is returned if found, otherwise an empty string. 



### hull.vidispine.addon.library.reference

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_REFERENCE_: A reference in the form of a `_HT*` reference, e.g. `hull.config.specific.my_switch`, which may be used to look up a field in `values.yaml`.

_TO_LOWER_: If true, the retrieved value for _REFERENCE_ is converted to lower case.

Usage:

Looks up a value from the `values.yaml` using a `_HT*` transformation with _REFERENCE_ as argument. Optionally the returned value can be lower cased before returning it.



### hull.vidispine.addon.library.reference.in

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_REFERENCE_: A reference in the form of a `_HT*` reference, e.g. `hull.config.specific.my_switch`, which may be used to look up a field in `values.yaml`.

_CHECK_: One or more values. If multiple values are used they need to be seperated with `,`

_CASE_SENSITIVE_: If true, the check of value retrieved by _REFERENCE_ against `CHECK` values is considering the casing, otherwise it is case-invariant which is the default

Usage:

Upon providing one or a list of values in the `CHECK` parameters, the return value indicates whether the current value resolved from _REFERENCE_ is in the given values or not. Optionally consider case in the check by setting `_CASE_SENSITIVE_` to `true`.



### hull.vidispine.addon.library.refernce.conditional.value

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_REFERENCE_: A reference in the form of a `_HT*` reference, e.g. `hull.config.specific.my_switch`, which may be used to look up a field in `values.yaml`. The reference must be a boolean field.

_VALUE_TRUE_: The value to return in case the value resolved from _REFERENCE_ is `true`

_VALUE_FALSE_: The value to return in case the value resolved from _REFERENCE_ is `false`

Usage:

Checks whether the value resolved from _REFERENCE_ is `true` or `false` and returns provided `VALUE_TRUE` or `VALUE_FALSE` in the respective case.



### hull.vidispine.addon.library.refernce.in.conditional.value

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_REFERENCE_: A reference in the form of a `_HT*` reference, e.g. `hull.config.specific.my_switch`, which may be used to look up a field in `values.yaml`.

_CHECK_: One or more values. If multiple values are used they need to be seperated with `,`

_CASE_SENSITIVE_: If true, the check of the value resolved from _REFERENCE_ against `CHECK` values is considering the casing, otherwise it is case-invariant which is the default

_VALUE_TRUE_: The value to return in case the value resolved from _REFERENCE_ is contained in the `CHECK` values

_VALUE_FALSE_: The value to return in case the value resolved from _REFERENCE_ is not contained in the `CHECK` values

Usage:

Checks whether the value resolved from _REFERENCE_ is in a list of values provided by `CHECK` which is the same as `hull.vidispine.addon.library.reference.in`, but returns provided `VALUE_TRUE` or `VALUE_FALSE` in the respective case.



### hull.vidispine.addon.library.reference.path

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_REFERENCE_: A reference in the form of a `_HT*` reference, e.g. `hull.config.specific.my_switch`, which may be used to look up a field in `values.yaml`. In this method that resolved value determines a subfolder to be returned in the file path. Optional field unless `FORCE_SUBFOLDER` is not set to true (see below), if it returns empty, no subfolder is added to the returned path. 

_FILE_: The name of the file to get the relative path for

_FORCE_SUBFOLDER_: If true, a subfolder must be present in the path to be returned. If no subfolder is resolved via the _REFERENCE_ field, the complete path returned is empty.

Usage:

Can be called to dynamically determine a subfolder for a file to load depending on another fields value in the `values.yaml`.



### hull.vidispine.addon.library.systemtype

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_TO_LOWER_: If true, the `systemType` value is converted to lower case

Usage:

Looks up the `systemType` which is expected to be set at `.Values.hull.config.specific.systemType` and optionally lower cases it before returning it.



### hull.vidispine.addon.library.systemtype.in

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_CHECK_: One or more `systemType` values. If multiple values are used they need to be seperated with `,`

_CASE_SENSITIVE_: If true, the check of `systemType` against `CHECK` values is considering the casing, otherwise it is case-invariant which is the default

Usage:

Upon providing one or a list of values in the `CHECK` parameters, the return value indicates whether the current `systemType` is in the given values or not. Optionally consider case in the check by setting `_CASE_SENSITIVE_` to `true`.



### hull.vidispine.addon.library.systemtype.in.conditional.value

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_CHECK_: One or more `systemType` values. If multiple values are used they need to be seperated with `,`

_CASE_SENSITIVE_: If true, the check of `systemType` against `CHECK` values is considering the casing, otherwise it is case-invariant which is the default

_VALUE_TRUE_: The value to return in case `systemType` is contained in the `CHECK` values

_VALUE_FALSE_: The value to return in case `systemType` is not contained in the `CHECK` values

Usage:

Checks whether `systemType` is in a list of values provided by `CHECK` which is the same as `hull.vidispine.addon.library.systemtype.in`, but returns provided `VALUE_TRUE` or `VALUE_FALSE` in the respective case.



### hull.vidispine.addon.library.systemtype.path

Parameters:

_PARENT_CONTEXT_: The Helm charts global context

_FILE_: The file to retrieve from the `systemType` specific folder

_FORCE_SUBFOLDER_: If true, a subfolder must be present in the path to be returned. If no subfolder is resolved via the `systemType` field, the complete path returned is empty.

Usage:

Returns a path constructed from `systemType`/`FILE` so a particular file for the given system.

### hull.vidispine.addon.library.java.heap

Parameters:

_PARENT_CONTEXT_: The Helm charts global context, passed automatically by `_HT/`

_SOURCE_PATH_: The path of the value the function is called for. HULL provides it in `_HT/` and `_HT!` transformations, pass it on with `SOURCE_PATH:(index . "SOURCE_PATH")`. The function takes the container from this path, so the call names no container that could differ from the one it is in.

_SETTINGS_: The dotted path of a dictionary in the values, e.g. `"hull.config.specific.components.vidicore.custom.java"`, or the dictionary itself. It holds the heap settings:

- `heap`: a fixed maximum heap
- `maxRamPercentage`: a percentage of the memory the JVM sees, the way heaps were sized before this function
- `defaultHeap`: the heap when the container has no memory limit
- `nativeReserve`: memory kept free for everything outside the heap, such as metaspace, threads, code cache, direct buffers and malloc (default `1Gi`)
- `maxHeapPercentage`: upper bound of the heap in percent of the memory limit (default `75`)
- `minHeapPercentage`: lower bound of the heap in percent of the memory limit (default `50`)

Usage:

Returns the option that sets the maximum heap of a JVM, to be used in `JAVA_OPTS` or a similar variable. The first rule that applies wins:

1. The container's `env` already sets the heap in `JDK_JAVA_OPTIONS` or `JAVA_TOOL_OPTIONS`, with `-Xmx`, `-XX:MaxHeapSize=`, `-XX:MaxRAMPercentage=` or `-XX:MaxRAM=`: `-XX:+UseContainerSupport`, the JVM's default, so that setting stays in effect. The JVM reads both variables before the command line, so an `-Xmx` from this function would override them.
2. `heap` is set: `-Xmx` with that size.
3. `maxRamPercentage` is set: `-XX:MaxRAMPercentage=<value>`. The JVM then sizes the heap from the container's memory limit or, without one, from the memory of the node.
4. The container has `resources.limits.memory`: `-Xmx` with the limit minus `nativeReserve`, but at most `maxHeapPercentage` and at least `minHeapPercentage` of the limit.
5. Otherwise: `-Xmx` with `defaultHeap`.

A percentage alone does not work well: without a memory limit the JVM sizes its heap from the whole node, and with a limit it ignores that the memory outside the heap does not grow with the limit. JDKs before 17.0.20 additionally don't see the container's limit on cgroup v2 nodes with kernel 7.0. An explicit `-Xmx` behaves the same with every JDK.

The result is in whole MiB (`-Xmx<n>m`), rounded down. The memory limit is read as a Kubernetes quantity (`8Gi`, `8000Mi`, `8G`, `8589934592`). `heap`, `defaultHeap` and `nativeReserve` also accept JVM sizes such as `4g` or `512m`, read the way the JVM reads them (`4g` is 4 GiB).

Rendering fails when the function is not called from a value of a container below `hull.objects` (`pod.containers` or `pod.initContainers` of a workload, for a cronjob below `job`), when _SETTINGS_ is not a dictionary, when `heap` is not below the container's memory limit, when there is neither a limit nor a `defaultHeap`, when a size can't be read, and when the memory limit is itself a HULL transformation (it is read before the transformations below the container are resolved). The limit is read from the container's own `resources` only. A limit that comes from `_HULL_OBJECT_TYPE_DEFAULT_`, from `sources` or from a LimitRange in the namespace is not seen.

Example:

When the heap option is the whole value, call the function with `_HT/`:

```yaml
hull:
  config:
    specific:
      components:
        vidicore:
          custom:
            java:
              defaultHeap: 6Gi
              nativeReserve: 1536Mi
  objects:
    statefulset:
      vidicore:
        pod:
          containers:
            vidicore:
              env:
                JAVA_OPTS:
                  value: _HT/hull.vidispine.addon.library.java.heap:SOURCE_PATH:(index . "SOURCE_PATH"):SETTINGS:"hull.config.specific.components.vidicore.custom.java"
```

To combine it with other options, embed the `_HT/` call in a `_HT!` transformation and end it with `/TH_`. Put each embedded `_HT/` call on a line of its own: HULL takes everything up to the last `/TH_` of a line as one call.

```yaml
                JAVA_OPTS:
                  value: |
                    _HT!
                      -XX:+CrashOnOutOfMemoryError
                      {{ _HT/hull.vidispine.addon.library.java.heap:SOURCE_PATH:(index . "SOURCE_PATH"):SETTINGS:"hull.config.specific.components.vidicore.custom.java"/TH_ }}
                      -Dcom.vidispine.site=VX
```

For `resources.limits.memory` of the `vidicore` container this gives:

- `8000Mi` --> `-XX:+CrashOnOutOfMemoryError -Xmx6000m -Dcom.vidispine.site=VX` (8000 - 1536 = 6464, capped at 75 % of the limit)
- `2Gi` --> `-XX:+CrashOnOutOfMemoryError -Xmx1024m -Dcom.vidispine.site=VX` (2048 - 1536 = 512, raised to 50 % of the limit)
- no limit --> `-XX:+CrashOnOutOfMemoryError -Xmx6144m -Dcom.vidispine.site=VX` (`defaultHeap`)



### hull.vidispine.addon.library.memory.mebibytes

Parameters:

_QUANTITY_: A memory size

_JAVA_SIZES_: If true, JVM sizes such as `4g` or `512m` are accepted too

_LABEL_: The name of the setting, used in the error message

Usage:

Returns the size in whole MiB, rounded down. Kubernetes quantities with binary (`Ki` to `Ei`) or decimal (`k` to `E`) suffixes, with an exponent or as plain bytes are understood. Rendering fails for anything else. That includes `512m`, which Kubernetes would read as 0.512 bytes, unless _JAVA_SIZES_ is true.



# GitHub Actions Workflows

The workflows in _.github/workflows_ replace the Azure DevOps pipelines described below. Until the switch, both run.

- _gated.yml_ tests every pull request into _master_, _main_ and _release-*_: Gauge runs once per Helm version of its list, each as its own job, and the _hull-integration_ image is built without a push. The job _Gated_ fails when one of them fails, it is the check to require in the branch protection.
- _release.yml_ is started by hand on the release branch: _Actions_ > _Release_ > _Run workflow_. It has the options of the release pipeline: _run-tests_, _dev-no-chart-push_, _provenance_ and _sbom_. It builds and pushes the image, then publishes the chart as a GitHub release and in the index on _gh-pages_, and waits until GitHub Pages serves it. It needs the environment _release_ with the secrets _VIDINET_REGISTRY_USERNAME_ and _VIDINET_REGISTRY_PASSWORD_ of an account that can push to _cr.vidinet.net/hull_.
- _test.yml_ is the Gauge job that both call.

Changes against the pipelines: the Python packages go into a virtual environment, Helm and chart-releaser are checked against their published checksums, and the tag of a GitHub release points to the released commit, not to the head of _master_.

# Test Pipeline _azure-pipelines-gated.yml_

*Note: This is not a full documentation, only a note on what I found and how to resolve some issues.*

Both the test pipeline and the release pipeline can use the common template _azure-pipelines-test.yml_.

The test pipeline installs the _Gauge_ test tool and runs tests against various versions of Helm.

1. Download and execute a script, which will select and update a proper Gauge version.
2. The script installs Gauge.
3. Gauge is started for each Helm version and runs the tests.
4. Test build an image from the _images/hull-integration/Dockerfile_.

## Troubleshooting

- Gauge download fails, log shows empty URL: Can be a temporary error, try again later!
- Gauge install with _pip_ fails with messages like "_ERROR: Cannot uninstall ..., RECORD file not found._": 
  - _pip_ can't remove or overwrite components from OS package manager.
  - Happened when switching agent to Ubuntu 24.04, from 22.04.
  - Added option _--ignore-installed_ to _pip install_: Use own components, don't try to mess with OS installs. 
- Gauge execution in test fails with incompatible packages, such as _protobuf_.
  - Update the version in file _requirements.txt_ to a compatible one.
  - Gauge (gencode part) is quite tolerant towards higher _protobuf_ versions, even across major versions.

## Future Options

- Use a Python Virtual Environment, to reduce trouble with package incompatibilities.
- Use a dependency manager instead of manually editing files like _requirements.txt_.
- Higher security precautions when downloading and executing external components.

# Release Pipeline _azure-pipelines.yml_

*Note: This is not a full documentation, only a note on what I found and how to resolve some issues.*

Builds and pushes the _cr.vidinet.net/hull/hull-integration_ image and creates a Helm chart with it.

Can optionally also run tests. If so, use a shorter range, initial to latest versions in the major 3.x, 4.x ranges.

## Rootless Image After _1.36.2_

Image versions greater than _1.36.2_ no longer run as _root_ user by default, and have no more separate _-noroot_ image variant.

If user _root_ is still needed, it must be configured in Kubernetes or upon _docker run_. Note that the command _update-ca-certificates_, which typically needs _root_, also works on a writable mounted directory _/etc/ssl/certs_, which is currently the way to do it in Kubernetes. If it can't update due to missing write rights, it ends without updating, but doesn't fail with error.

## Development Test Mode

When checking "_Create images with tag :dev, don't push helm chart_" in the pipeline menu, the image will be built with a _dev_ tag instead of the version. The script still writes the original version out, so it can be seen in the logs.

_:dev_ images are always pushed, including over an image of the same name. A Helm chart is built, but not uploaded.

## Docker Provenance and SBOM (experimental, off by default)

The pipeline can use the Docker `--provenance` and `--sbom` parameters to generate these attestations.

Difference to regular build. Only when one of these options is enabled:
- Generates an OCI image
- Manifest with _index_ instead of single _manifest_ as _mediaType_.
- A dedicated Docker builder, using _docker-container_ instead of the default _docker_ driver.
  - Changing Docker image storage to _containerd_ could also enable provenance and SBOM.
- This does **not** affect the manifests of Helm charts, where we currently perform manifest modifications.

Formats and content:
- Provenance: _SLSA_. Contains image build information.
- SBOM: _SPDX_. Information about used components, e.g. application, runtime and OS packages.

### SBOM vs. Mend SBOM

Very different from Docker SBOM: We currently generate HTML files with license texts, which we call SBOM, from Mend, and attach them to the Helm charts of our releases, e.g. VidiFlow applications, which typically contain multiple images.

Docker SBOMs are per image and in machine-readable SPDX format. We have no use for them yet, and they might compete with an implementation using Mend.

# Update with Mend Renovate

This repo contains a GitHub workflow (similar to Azure DevOps pipeline) to update the Docker images and versions installed in a _Dockerfile_ build.  
Renovate currently has all managers enabled by default, so any match might trigger an update. Only _major_ version updates are globally blocked; individual configurations may block _minor_ and limit updates to _patch_ versions.

Files:
- _.github\workflows\renovate.yml_ - The GitHub workflow.
- _renovate.json_ - The Renovate configuration.
- _hull-vidispine-addon.yaml_ - contains versions of tool images with annotation comments for Renovate.

A _schedule:_ entry with a crontab specifies automated runs. Currently: 2:37AM UTC, Monday to Friday.

Main parts of the _renovate.json_ configuration are the _packageRules_ and _customManagers_. Some configuration values are set or created programmatically in the workflow file _renovate.yml_ (like pipeline in Azure DevOps), then submitted to Renovate as _env:_ variables.

_packageRules_ with a setting _"enabled": false_ are typically used to block undesirable auto-updates, such as _major_ versions.

This Renovate workflow only affects its own Git repository, no need to access others.

## Create GitHub Fork for Renovate Workflow Edits

Default branch (_master_) is required for GitHub workflow runs in these cases:
- New GitHub workflow: Needs a _.yml_ definition in default branch _.github/workflows/_.
  - Once it exists in _master_, the branch to run from can be chosen at execution time.
  - The _schedule:_ is also always used from default branch.
- _renovate.json_: Is **always** taken from default _master_ branch, **not** another base branch to update!
  - A Renovate option *RENOVATE_USE_BASE_BRANCH_CONFIG: merge* (as environment variable) exists, but the merge result may be different from a modified working branch _renovate.json_.

Opposed to this, non-default Renovate parts, such as the _update-checksum.sh_ script, are **always** executed from the branch to update (Renovate base branch) - the work branch checkout, if it's not the default!

Therefore, any modifications that may change the _renovate.json_, or other Renovate standard config files, should happen on a repository fork, that includes the default/_master_ branch, so that it can be modified and used within the fork.

## GitHub Environment and Secrets

The workflow needs a GitHub environment _renovate-vidispine-content-wf_, specified in _.github\workflows\renovate.yml_, where secret and environment variable values can be configured.

Secrets:
- *GITHUB_TOKEN*: Automatically created, access to GitHub repository.
- *VIDINET_REGISTRY_USERNAME*: User for _cr.vidinet.net_ (still needs user+pw credentials)
- *VIDINET_REGISTRY_PASSWORD*: Password for _cr.vidinet.net_ (still needs user+pw credentials)

As of now, only simple read access is needed for the _cr.vidinet.net_ registry.

## Renovate and CI Checks, Automerge

- Scheduled runs: one pull request per base branch, auto-merged after the CI checks, without manual review if it only touches the usual update files. Base branches: *SCHEDULED_BASE_BRANCHES* in _renovate.yml_.
- Manual runs: The default configuration creates pull requests for manual approval and merge. It only targets the default branch, if not configured otherwise. 

CI checks or automerge require an app token, as it is created in _renovate.yml_!

## Allowed File Changes

Only PRs that change nothing but these files are approved and merged automatically (_ALLOWED_ in the _approve_ job of _renovate.yml_). Renovate scans all files that aren't excluded, so other changes are possible; they need a manual review. If needed, add files that can receive legitimate updates, and remove files that no longer do.

Currently (relative paths):
- _.github/workflows/renovate.yml_ - Versions of GitHub actions in the workflow.
- _images/hull-integration/Dockerfile_ - Ubuntu base image, PowerShell and ORAS versions.
- _hull-vidispine-addon/hull-vidispine-addon.yaml_ - Versions of tool images (currently only our own, _cr.vidinet.net_).

Automatic approval for automerge only if every commit is authored by the Renovate app's bot account and signed by GitHub, and the approval is bound to the checked _head_ commit. A later push removes it (Rule "Dismiss stale approvals on push" must be set in the GitHub ruleset). 

## Ignored Test Folders

File paths under any _files/test/_ directory structure are marked as ignored through the _ignorePaths_ setting. They require manual updates (Dockerfile and Python code).

## Default Settings

The setting _"extends": ["config:recommended"]_ adds a default configuration, delivered with the currently running Renovate. Further settings extend this.

See also: https://docs.renovatebot.com/presets-config/

## Default _minimumReleaseAge_

To prevent supply chain attacks, the Renovate setting _minimumReleaseAge_ has a default value like _2 days_. There will be no updates to new versions, which have been published less than 2 days ago.

Our own Docker images, from _cr.vidinet.net_, have no _minimumReleaseAge_. These are themselved updated by Renovate with a time buffer and do not need an additional time buffer here.

## Docker Images

Controlled by annotation comments with "_renovate:_"; example from _hull-vidispine-addon.yaml_:
```yaml
  images:
    dbTools:
      # renovate: datasource=docker depName=cr.vidinet.net/vpms/dbtools
      tag: 4.0.0
```
Note that this definition is different from most other Docker image settings in YAML files. It is an image-tag values definition, which is later inserted into other YAML via template variables. 

The _depName_ in the annotation must contain the whole image name _cr.vidinet.net/vpms/dbtools_. _cr.vidinet.net_ is the registry, _vpms/dbtools_ the repository. The Renovate _customManager_ of type _regex_ captures the annotation variables via regex in _matchStrings_.

Currently only affecting file _hull-vidispine-addon.yaml_.

Example for later usage in *hull-vidispine-addon/templates/_library.tpl*:
```yaml
{{ $dbToolsDefaultVersion := $parent.Values.hull.config.general.data.installation.config.images.dbTools.tag }}
# [...]
  copy-custom-scripts:
    image:
      repository: {{ dig "images" "dbTools" "repository" "vpms/dbtools" $parent.Values.hull.config.specific }}
      tag: {{ (dig "images" "dbTools" "tag" (dig "tags" "dbTools" $dbToolsDefaultVersion $parent.Values.hull.config.specific) $parent.Values.hull.config.specific) | toString | quote }}
    args:
      # [...]
```


## Dockerfile Configurations

Affects base image versions and components installed in Dockerfiles. Example in _Dockerfile_:
```dockerfile
FROM ubuntu:noble-20261110@sha256:73b999393d07f2bf65a40373778a44dc9a6d54ad7718d29247d8ff9413c4d6a8
# renovate: datasource=github-releases depName=PowerShell/PowerShell
ARG PS_VERSION=7.6.3
# Kept in sync with PS_VERSION by the postUpgradeTask checksum hook (see below).
ARG PS_CHECKSUM=f03200f25c511583c648aecb8d8ce75789db2cf668b39803ee639476d716a3dd
```

The file filter in _customManagers_ applies to files starting with _Dockerfile_.

### Checksum hook (PowerShell + ORAS)

Downloaded components are verified against a checksum that is **stored in the Dockerfile** (`ARG PS_CHECKSUM`, `ARG ORAS_CHECKSUM`), not fetched live at build time. To keep those checksums in sync with the versions automatically, Renovate runs a [postUpgradeTask](https://docs.renovatebot.com/configuration-options/#postupgradetasks) after each bump:

- _renovate.json_ → `postUpgradeTasks` calls `bash .github/renovate/update-checksum.sh {{{depName}}} {{{newVersion}}}` (`executionMode: update`, once per dependency) and adds the changed _Dockerfile*_ to the same PR (`fileFilters`).
- [.github/renovate/update-checksum.sh](../.github/renovate/update-checksum.sh) fetches the official release checksum file for the new version and rewrites the matching `ARG <NAME>_CHECKSUM=` line in every Dockerfile.
- So a single Renovate PR contains **both** the version bump and its new checksum. The build stays offline (no live checksum fetch).

**Self-hosted-only!**: `postUpgradeTasks` commands must match the `allowedCommands` allowlist, set as `RENOVATE_ALLOWED_COMMANDS` in [renovate.yml](../.github/workflows/renovate.yml). Renovate via `renovatebot/github-action` is self-hosted, so this is available; the Mend-hosted app disables it.

### ORAS

Tracked via a "_# renovate:_" annotation over *ARG ORAS_VERSION=* (datasource `github-releases`, depName `oras-project/oras`), resolved by the same _customManagers_ entry as PowerShell. The `ARG ORAS_CHECKSUM` is refreshed automatically by the checksum hook described above. Major updates are blocked by the global _packageRules_ rule.

### Base Image _ubuntu_

No annotation comment. Always stays on given version like _24.04_, but the _@sha256:_ digest is updated to the latest version. Note that the digest is decisive for what image is installed, if present, not the version tag like _24.04_!

### PowerShell Core

Annotation comment "_# renovate:_" over *ARG PS_VERSION=*, resolved in _renovate.json_ _customManagers_. 

Uses a GitHub release instead of one from Microsoft. The `.deb` is verified against the stored `ARG PS_CHECKSUM`, which the checksum hook (see above) keeps in sync with `PS_VERSION` on every bump - so verification no longer depends on a live checksum download at build time.

Version range specified by **Regex** in _renovate.json_ _packageRules_. Stays within the _major-minor_ version range. Typically with an even minor number, marking LTS versions like _7.6_.

## Other Updates

When all Renovate managers are enabled by default, updates can happen in other places.
This includes the Renovate workflow file itself, _renovate.yml_, where GitHub Actions may receive version updates.

### Update Version Ranges

Most parts receive updates in the _minor.patch_ range: _12.34.5_ to _12.35.0_, but not to _13.0.0_.

#### _patch_ Versions Only

Update range is limited to _patch_ versions in some cases (e.g. _1.36.4_ to _1.36.5_, but not to _1.37.1_):
- Dependencies with Kubernetes _major.minor_ version part, such as the _vpms/kubectl-tools_ image.
- Dependencies where _minor_ version updates may contain breaking changes: _ORAS_.

Limiting updates to _patch_ requires _separateMinorPatch: true_; otherwise no _patch_ update is made once a newer _minor_ exists. Not needed for a regex range (PowerShell) or digest-only updates (no longer used).

#### Update Except Digest-Only

A digest-only update is excluded. This treats a tag as immutable and binds it to a digest. The digest can only be changed, when a new tag is set. The tag update range can be configured as desired (_patch, minor, major_). This helps prevent supply chain attacks, where a malicious image is pushed over a legitimate tag:
- Used for Ubuntu base image in _Dockerfile_: In a tag like `noble-20261110.1`, a change of date and incremental suffix `.1` is treated as a _patch_ version update. `noble` stands for _major.minor=24.04_. 