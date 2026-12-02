{{- define "hull.vidispine.addon.library.safeGetString" -}}
{{- $current := (index . "DICTIONARY") }}
{{- $dotKey := (index . "KEY") }}
{{- $path := splitList "." $dotKey -}}
{{- $keyFound := true -}}
{{- $result := "" }}
{{- range $key := $path -}}
{{- if (and (hasKey $current $key) ($keyFound)) -}}
{{- $current = (index $current $key) }}
{{- else -}}
{{- $keyFound = false -}}
{{- end -}}
{{- end -}}
{{- if (and $keyFound (not (or (typeIs "map[string]interface {}" $current) (typeIs "[]interface {}" $current) (kindIs "invalid" $current)))) -}}
{{- $current | toString -}}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.get.endpoint.uri.exists" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $endpointKey := "" }}
{{- if (hasKey . "KEY") }}
{{- $endpointKey = (index . "KEY") }}
{{- end -}}
{{- if (hasKey . "ENDPOINT") }}
{{- $endpointKey = (index . "ENDPOINT") }}
{{- end -}}
{{- $uri := default "api" (index . "URI") }}
{{- $endpoints := $parent.Values.hull.config.general.data.endpoints -}}
{{- $external := printf "%s.uri.%s" $endpointKey $uri -}}
{{- $internal := printf "%sInternal" $external -}}
{{- if (or (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" $internal)) "") 
            (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" $external)) "")) -}}
true
{{- else -}}
false
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.get.endpoint.uri.info" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $endpoint := (index . "ENDPOINT") }}
{{- $uri := default "api" (index . "URI") }}
{{- $info := default "uri" (index . "INFO") }}
{{- $ignoreInternal := default false (index . "IGNORE_INTERNAL") }}
{{- $endpoints := $parent.Values.hull.config.general.data.endpoints -}}
{{- $external := printf "%s.uri.%s" $endpoint $uri -}}
{{- $internal := printf "%sInternal" $external -}}
{{- if (or (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" $internal)) "") 
            (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" $external)) "")) -}}
    {{- $selectedEndpoint := "" -}}
    {{- if $ignoreInternal -}}
      {{- $selectedEndpoint = index (index $endpoints $endpoint).uri $uri -}}
    {{- else -}}
      {{- $selectedEndpoint = default (index (index $endpoints $endpoint).uri $uri) (index (index $endpoints $endpoint).uri (printf "%sInternal" $uri)) -}}
    {{- end -}}
    {{- $host := (regexSplit ":" (urlParse $selectedEndpoint).host -1) | first | trim -}}
    {{- $netloc := (urlParse $selectedEndpoint).netloc -}}
    {{- $path := (urlParse $selectedEndpoint).path -}}
    {{- $scheme := regexSplit ":" $selectedEndpoint -1 | first -}}
    {{- $port := "0" -}}
    {{- $portDerived := false -}}
    {{- if (contains ":" (urlParse $selectedEndpoint).host) -}}
      {{- $port = (regexSplit ":" (urlParse $selectedEndpoint).host -1) | last | trim | int -}}
    {{- else -}}
        {{- if (hasPrefix "http" $selectedEndpoint) -}}
            {{- $port = 80 -}}
            {{- $portDerived = true -}}
        {{- end -}}
        {{- if (hasPrefix "https" $selectedEndpoint) -}}
            {{- $port = 443 -}}
            {{- $portDerived = true -}}
        {{- end -}}
    {{- end -}}
    {{- if (eq $info "uri") -}}
      {{- $selectedEndpoint -}}
    {{- end -}}
    {{- if (or (eq $info "hostname") (eq $info "host")) -}}
      {{- $host -}}
    {{- end -}}
    {{- if (eq $info "port") -}}
      {{- $port -}}
    {{- end -}}
    {{- if (eq $info "scheme") -}}
      {{- $scheme -}}
    {{- end -}}
    {{- if (eq $info "netloc") -}}
      {{- $netloc -}}
    {{- end -}}
    {{- if (eq $info "path") -}}
      {{- $path -}}
    {{- end -}}
    {{- if (eq $info "base") -}}
      {{- if (and (gt $port 0) (not $portDerived)) -}}
        {{- printf "%s://%s:%s" $scheme $host (toString $port) -}}
      {{- else -}}
        {{- printf "%s://%s" $scheme $host -}}
      {{- end -}}
    {{- end -}}
{{- else -}}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.get.endpoint.key" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $endpointType := (index . "TYPE") }}
{{- $response := "" }}
{{- if (hasKey $parent.Values.hull.config.general.data "endpoints") -}}
  {{- $endpoints := $parent.Values.hull.config.general.data.endpoints -}}
  {{- if (eq $endpointType "database") -}}
    {{- if (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "mssql.uri.address")) "") -}}
    mssql
    {{- else -}}
      {{- if (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "postgres.uri.address")) "") -}}
      postgres
      {{- else -}}
        {{- $foundEndpoint := false -}}
        {{- range $endpointKey, $endpointValue := $endpoints -}}
          {{- if (and (ne "" (dig "application" "" $endpointValue)) (not $foundEndpoint)) -}}
            {{- if (eq (dig "application" "" $endpointValue) "postgres") -}}
              {{- $endpointKey -}}
              {{- $foundEndpoint = true -}}
            {{- end -}}
            {{- if (eq (dig "application" "" $endpointValue) "msssql") -}}
              {{- $endpointKey -}}
              {{- $foundEndpoint = true -}}
            {{- end -}}
          {{- end -}}
        {{ end }}
      {{- end -}}
    {{- end -}}
    
  {{- else -}}
    {{- if (eq $endpointType "index") -}}
      {{- $internal := "opensearch.uri.apiInternal" -}}
      {{- $external := "opensearch.uri.api" -}}
      {{- if (or (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "opensearch.uri.apiInternal")) "") 
                (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "opensearch.uri.api")) "")) -}}
      opensearch
      {{- end -}}
    {{- else -}}
      {{- if (eq $endpointType "messagebus") -}}
        {{- if (or (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "rabbitmq.uri.amqInternal")) "") 
          (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "rabbitmq.uri.amq")) "")) -}}
        rabbitmq
        {{- end -}}
        {{- if (or (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "activemq.uri.amqInternal")) "") 
          (ne (include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoints "KEY" "activemq.uri.amq")) "")) -}}
        activemq
        {{- end -}}
      {{- else -}}
        {{ $endpointType }}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- else -}}
""
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.get.endpoint.application" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $endpointType := (index . "TYPE") -}}
{{- $endpointType := (index . "ENDPOINT") -}}
{{- $endpointKey := default (include "hull.vidispine.addon.library.get.endpoint.key" (dict "PARENT_CONTEXT" $parent "TYPE" $endpointType)) (index . "ENDPOINT") -}}
{{- $endpoints := list "postgres" "mssql" "rabbitmq" "activemq" "opensearch" -}}
{{- if (has $endpointKey $endpoints) -}}
{{- $endpointKey -}}
{{- else -}}
{{- $endpoint := (index $parent.Values.hull.config.general.data.endpoints $endpointKey) }}
{{- if (ne "" (dig "application" "" $endpoint)) -}}
{{- $endpoint.application -}}
{{- else -}}
""
{{- end -}}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.get.endpoint.info" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $info := (index . "INFO") }}
{{- $endpointType := (index . "TYPE") }}
{{- $component := default "" (index . "COMPONENT") }}
{{- $endpointKey := default (default (include "hull.vidispine.addon.library.get.endpoint.key" (dict "PARENT_CONTEXT" $parent "TYPE" $endpointType)) (index . "KEY")) (index . "ENDPOINT") }}
{{- $endpointApplication := include "hull.vidispine.addon.library.get.endpoint.application" (dict "PARENT_CONTEXT" $parent "ENDPOINT" $endpointKey) }}
{{- $endpoint := (index $parent.Values.hull.config.general.data.endpoints $endpointKey) }}
{{- if (eq $endpointType "database") -}}
  {{- $databasePort := -1 }}
  {{- $databaseHost := (regexSplit "," $endpoint.uri.address -1) | first | trim }}
  {{- if (contains "," $endpoint.uri.address) }}
    {{- $databasePort = (regexSplit "," $endpoint.uri.address -1) | last | trim -}}
  {{- else -}}
    {{- if (eq $endpointApplication "postgres") -}}
      {{- $databasePort = 4532 }}
    {{- else -}}
      {{- $databasePort = 1433 }}
    {{- end -}}
  {{- end -}}
  {{- if (or (eq $info "hostname") (eq $info "host")) -}}
    {{- $databaseHost -}}
  {{- end -}}
  {{- if (eq $info "port") -}}
    {{- $databasePort -}}
  {{- end -}}
  {{- if (eq $info "usernamesPostfix") -}}
    {{- dig "auth" "basic" "usernamesPostfix" "" $endpoint -}}
  {{- end -}}
  {{- if (eq $info "adminUsername") -}}
    {{- dig "auth" "basic" "adminUsername" "" $endpoint -}}
  {{- end -}}
  {{- if (eq $info "adminPassword") -}}
    {{- dig "auth" "basic" "adminPassword" "" $endpoint -}}
  {{- end -}}
  {{- if (eq $info "connectionString") -}}
    {{- if (eq $endpointApplication "mssql") -}}
      Data Source=
      {{- printf "%s,%s" $databaseHost (toString $databasePort) -}}
      ;Initial Catalog=
      {{- (index $parent.Values.hull.config.specific.components $component).database.name -}}
      ;MultipleActiveResultSets=true;User ID=
      {{- (index $parent.Values.hull.config.specific.components $component).database.username -}}
      ;Password={{- (index $parent.Values.hull.config.specific.components $component).database.password -}}
      ;Connect Timeout=
      {{- $timeout := include "hull.vidispine.addon.library.safeGetString" (dict "DICTIONARY" $endpoint "KEY" "options.timeout") -}}
      {{- if (ne $timeout "") -}}
      {{- printf "%s" $timeout -}}
      {{- else -}}
      {{- printf "%s" 60 -}}
      {{- end -}}
    {{- end -}}
    {{- if (eq $endpointApplication "postgres") -}}
      Server=
      {{- $databaseHost -}}
      ;Port=
      {{- (toString $databasePort) -}}
      ;Database=
      {{- (dig "database" "name" "" (index $parent.Values.hull.config.specific.components $component)) | lower -}}
      ;User ID=
      {{- (dig "database" "username" "" (index $parent.Values.hull.config.specific.components $component)) | lower -}}
      {{- (dig "auth" "basic" "usernamesPostfix" "" $endpoint) | lower -}}
      ;Password=
      {{- (dig "database" "password" "" (index $parent.Values.hull.config.specific.components $component)) -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- if (eq $endpointType "messagebus") -}}
  {{- if (eq $info "connectionString") -}}
    {{- if (eq $endpointApplication "rabbitmq") -}}
      {{- $url := default $endpoint.uri.amq $endpoint.uri.amqInternal }}
      {{- $start := (regexSplit ":" $url -1) | first | trim -}}  
      {{- $remainder := trimPrefix (printf "%s://" $start) $url }}
      {{- if (and (contains ":" $remainder) (contains "@" $remainder)) }}
        {{- printf "%s" $url }}
      {{- else -}}
        {{- $username := dig "auth" "basic" "username" "" $endpoint -}}
        {{- $password := dig "auth" "basic" "password" "" $endpoint -}}
        {{- if (and (ne $username "") (ne $password "")) }}          
          {{- printf "%s://" $start -}}
          {{- $username -}}
          {{- printf "%s" ":" }}
          {{- $password -}}
          {{- printf "@%s" $remainder }}
        {{- else -}}
          {{- printf "%s" $url }}
        {{- end -}}            
      {{- end -}}
    {{- end -}}    
  {{- end -}}
  {{- if (eq $info "vhost") -}}
    {{- if (eq $endpointApplication "rabbitmq") -}}
      {{- $url := default $endpoint.uri.amq $endpoint.uri.amqInternal }}
      {{- $start := (regexSplit ":" $url -1) | first | trim -}}
      {{- $end := (trimPrefix (printf "%s://" $start) $url) }}
      {{- $vhost := "/" -}}
      {{- if (and (contains "/" $end) (not (hasSuffix "/" $end))) -}}
      {{- $vhost = (regexSplit "/" $end -1) | last | replace "%2F" "/" | replace "%2f" "/" -}}
      {{- end -}}
      {{- $vhost }}
      {{- end -}}
  {{- end -}}
{{- end -}}
{{- end -}}



{{ define "hull.vidispine.addon.library.auth.secret.data" }}
{{ $parent := (index . "PARENT_CONTEXT") }}
{{ $endpoints := default nil (index . "ENDPOINTS") }}
{{ $endpointsList := keys $parent.Values.hull.config.general.data.endpoints | sortAlpha }}
{{ if (ne nil $endpoints) }}
{{ $endpointsList = regexSplit "," ($endpoints | trim) -1 }}
{{ end }}
{{ range $endpointInput := $endpointsList }}
{{ $endpointKey := include "hull.vidispine.addon.library.get.endpoint.key" (dict "PARENT_CONTEXT" $parent "TYPE" $endpointInput) }}
{{ if (hasKey (index $parent.Values.hull.config.general.data.endpoints $endpointKey) "auth") }}
{{ range $authType, $authValue := (index $parent.Values.hull.config.general.data.endpoints $endpointKey).auth }}
{{ range $entryKey, $entryValue := $authValue }}
{{ regexReplaceAll "-" ((printf "AUTH_%s_%s_%s" $authType $endpointInput $entryKey) | upper) "_" }}:
  inline: {{ default nil $entryValue }}
{{ end }}
{{ end }}
{{ end }}
{{ end }}
{{ range $k, $v := $parent.Values.hull.config.specific.components }}
{{ if (hasKey $v "auth") }}
{{ regexReplaceAll "-" ((printf "CLIENT_%s_ID" $k) | upper) "_" }}:
  inline: {{ $v.auth.clientId }}
{{ regexReplaceAll "-" ((printf "CLIENT_%s_SECRET" $k) | upper) "_" }}:
  inline: {{ $v.auth.clientSecret }}
{{ end }}
{{ end }}
{{ if (ne "" (dig "authservice" "auth" "token" "installationClientId" "" $parent.Values.hull.config.general.data.endpoints)) }}
CLIENT_AUTHSERVICE_INSTALLATION_ID:
  inline: {{ default "" $parent.Values.hull.config.general.data.endpoints.authservice.auth.token.installationClientId }}
{{ end }}
{{ if (ne "" (dig "authservice" "auth" "token" "installationClientSecret" "" $parent.Values.hull.config.general.data.endpoints)) }}
CLIENT_AUTHSERVICE_INSTALLATION_SECRET:
  inline: {{ default "" $parent.Values.hull.config.general.data.endpoints.authservice.auth.token.installationClientSecret }}
{{ end }}
{{ if (ne "" (dig "configportal" "auth" "token" "installationClientId" "" $parent.Values.hull.config.general.data.endpoints)) }}
CLIENT_CONFIGPORTAL_INSTALLATION_ID:
  inline: {{ default "" $parent.Values.hull.config.general.data.endpoints.configportal.auth.token.installationClientId }}
{{ end }}
{{ if (ne "" (dig "configportal" "auth" "token" "installationClientSecret" "" $parent.Values.hull.config.general.data.endpoints)) }}
CLIENT_CONFIGPORTAL_INSTALLATION_SECRET:
  inline: {{ default "" $parent.Values.hull.config.general.data.endpoints.configportal.auth.token.installationClientSecret }}
{{ end }}
{{ if (gt (len (keys (dig "registry" dict $parent.Values.hull.objects))) 1) }}
{{ range $name, $spec := $parent.Values.hull.objects.registry }}
{{ if (ne $name "_HULL_OBJECT_TYPE_DEFAULT_") }}
OCI_REGISTRY_SERVER:
  inline: {{ $spec.server }}
OCI_REGISTRY_USERNAME:
  inline: {{ $spec.username }}
OCI_REGISTRY_PASSWORD:
  inline: {{ $spec.password }}
{{ end }}
{{ end }}
{{ end }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.secret.data" }}
{{ include "hull.vidispine.addon.library.component.data" (merge . (dict "OBJECT_TYPE" "secret")) }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.configmap.data" }}
{{ include "hull.vidispine.addon.library.component.data" (merge . (dict "OBJECT_TYPE" "configmap")) }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.data" }}
{{ $parent := (index . "PARENT_CONTEXT") }}
{{ $component := (index . "COMPONENT") }}
{{ $objectType := default "secret" (index . "OBJECT_TYPE") }}
{{ $rendered := include "hull.util.transformation" (dict "PARENT_CONTEXT" $parent "SOURCE" ($parent.Values.hull.config)) | fromYaml }}
{{ $componentMounts := dig $component "mounts" $objectType dict $parent.Values.hull.config.specific.components }}
{{ $commonMounts := dig "common" "mounts" $objectType dict $parent.Values.hull.config.specific.components }}
{{ $components := keys $componentMounts $commonMounts | uniq | sortAlpha }}
{{ range $fileKey := $components }}
{{ $fileContent := "" }}
{{ if (or (hasSuffix ".json" $fileKey) (hasSuffix ".yaml" $fileKey)) }}
{{ $componentValue := dig $component "mounts" $objectType $fileKey dict $parent.Values.hull.config.specific.components }}
{{ $commonValue := dig "common" "mounts" $objectType $fileKey dict $parent.Values.hull.config.specific.components }}
{{ $fileContent = merge $componentValue $commonValue }}
{{ if (hasSuffix ".json" $fileKey) }}
{{ $fileContent = $fileContent | toPrettyJson }}
{{ end }}
{{ else }}
{{ if (ne "" (dig $component "mounts" $objectType $fileKey "" $parent.Values.hull.config.specific.components)) }}
{{ $fileContent = dig $component "mounts" $objectType $fileKey "" $parent.Values.hull.config.specific.components }}
{{ else }}
{{ if (ne "" (dig "common" "mounts" $objectType $fileKey "" $parent.Values.hull.config.specific.components)) }}
{{ $fileContent = dig "common" "mounts" $objectType $fileKey "" $parent.Values.hull.config.specific.components }}
{{ end }}
{{ end }}
{{ end }}
{{ $fileKey }}:
{{ if (hasSuffix ".json" $fileKey) }}
  inline: {{ $fileContent | toPrettyJson  }}
{{ else }}
{{ if (hasSuffix ".yaml" $fileKey) }}
  inline: {{ $fileContent | toYaml | quote }}
{{ else }}
  inline: {{ $fileContent }}
{{ end }}
{{ end }}
{{ end }}
{{ range $path, $_ := $parent.Files.Glob (printf "files/%s/mounts/%s/*" $component $objectType) }}
{{ if (not (has ($path | base) $components )) }}
{{ $path | base }}:
  path: {{ $path}}
{{ $componemts := append $components ($path | base) }}
{{ end }}
{{ end }}
{{ range $path, $_ := $parent.Files.Glob (printf "files/common/mounts/%s/*" $objectType) }}
{{ if (not (has ($path | base) $components )) }}
{{ $path | base }}:
  path: {{ $path}}
{{ end }}
{{ end }}
{{ if (eq $objectType "secret") }}
{{ if (index $parent.Values.hull.config.specific.components $component).database }}
{{ $database := (index $parent.Values.hull.config.specific.components $component).database }}
{{ $databaseKey := "" }}
{{ if hasKey $database "endpoint" }}
{{ $databaseKey = $database.endpoint }}
{{ else }}
{{ $databaseKey = include "hull.vidispine.addon.library.get.endpoint.key" (dict "PARENT_CONTEXT" $parent "TYPE" "database") }}
{{ end }}
{{ $databaseUsernamesPostfix := include "hull.vidispine.addon.library.get.endpoint.info" (dict "PARENT_CONTEXT" $parent "TYPE" "database" "INFO" "usernamesPostfix" "ENDPOINT" $databaseKey) }}
{{- $endpointApplication := include "hull.vidispine.addon.library.get.endpoint.application" (dict "PARENT_CONTEXT" $parent "ENDPOINT" $databaseKey) }}
{{ if (eq "mssql" $endpointApplication) }}
AUTH_BASIC_DATABASE_NAME:
  inline: {{ dig "name" "" (index $parent.Values.hull.config.specific.components $component).database }}
AUTH_BASIC_DATABASE_USERNAME:
  inline: {{ dig "username" "" (index $parent.Values.hull.config.specific.components $component).database }}
    {{ $databaseUsernamesPostfix }}
{{ end }}
{{ if (eq "postgres" $endpointApplication) }}
AUTH_BASIC_DATABASE_NAME:
  inline: {{ dig "name" "" (index $parent.Values.hull.config.specific.components $component).database | lower }}
AUTH_BASIC_DATABASE_USERNAME:
  inline: {{ dig "username" "" (index $parent.Values.hull.config.specific.components $component).database | lower }}
    {{ $databaseUsernamesPostfix | lower }}
{{ end }}
AUTH_BASIC_DATABASE_PASSWORD:
  inline: {{ dig "password" "" (index $parent.Values.hull.config.specific.components $component).database }}
database-connectionString:
{{ if (hasKey (index $parent.Values.hull.config.specific.components $component).database "connectionString") }}
  inline: {{ (index $parent.Values.hull.config.specific.components $component).database.connectionString }}
{{ else }}
  inline: {{ include "hull.vidispine.addon.library.get.endpoint.info" (dict "PARENT_CONTEXT" $parent "TYPE" "database" "INFO" "connectionString" "COMPONENT" $component "KEY" $databaseKey) }}
{{ end }}
{{ end }}
{{ if (eq (include "hull.vidispine.addon.library.get.endpoint.uri.exists" (dict "PARENT_CONTEXT" $parent "KEY" "rabbitmq" "URI" "amq")) "true") }}
rabbitmq-connectionString:
  inline: {{ include "hull.vidispine.addon.library.get.endpoint.info" (dict "PARENT_CONTEXT" $parent "TYPE" "messagebus" "INFO" "connectionString" "COMPONENT" $component "KEY" "rabbitmq") }}
{{ end }}
{{ end }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.ingress.rules" }}
{{ $parent := (index . "PARENT_CONTEXT") }}
{{ $componentInputs := (index . "COMPONENTS") }}
{{ $endpoint := default "vidiflow" (index . "ENDPOINT") }}
{{ $portName := default "http" (index . "PORTNAME") }}
{{ $pathType := default "ImplementationSpecific" (index . "PATHTYPE") }}
{{ $serviceName := default "" (index . "SERVICENAME") }}
{{ $staticServiceName := default false (index . "STATIC_SERVICENAME") }}
{{ $componentServiceNamesPrefix := default "" (index . "SERVICENAMES_PREFIX") }}
{{ $components := regexSplit "," ($componentInputs | trim) -1 }}
{{ if $components }}
{{ range $componentKebapCase := $components }}
{{ $componentParts := regexSplit ":" ($componentKebapCase | trim) -1 }}
{{ $localPortName := $portName }}
{{ $localComponentKebapCase := $componentKebapCase }}
{{ if (gt (len $componentParts) 1) }}
{{ $localComponentKebapCase = index $componentParts 0 }}
{{ $localPortName = index $componentParts 1 }}
{{ end }}
{{ $componentSnakeCase := (regexReplaceAll "-" $localComponentKebapCase "_") | trim }}
{{ $componentUri := camelcase $componentSnakeCase | untitle | toString }}
{{ $localComponentKebapCase }}:
  host: "{{ (urlParse (index (index $parent.Values.hull.config.general.data.endpoints $endpoint).uri $componentUri)).hostname }}"
  http:
    paths:
      {{ $localComponentKebapCase }}:
        path: {{ (urlParse (index (index $parent.Values.hull.config.general.data.endpoints $endpoint).uri $componentUri)).path }}
        pathType: {{ $pathType }}
        backend:
          service:
{{ if (eq $serviceName "") }}
            name: {{ printf "%s%s" $componentServiceNamesPrefix $localComponentKebapCase }}
{{ else }}
            name: {{ $serviceName }}
{{ end }}
            staticName: {{ $staticServiceName }}
            port:
              name: {{ $localPortName }}
{{ end }}
{{ end }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.job.database" }}
{{ $parent := (index . "PARENT_CONTEXT") }}
{{ $component := (index . "COMPONENT") }}
{{ $type := (index . "TYPE") }}
{{ $serviceAccountName := default (printf "%s-%s-db" (include "hull.metadata.fullname" (dict "PARENT_CONTEXT" $parent "COMPONENT" $component)) $type) (index . "SERVICEACCOUNTNAME") }}
{{ $createScriptConfigMap := default nil (index . "CREATE_SCRIPT_CONFIGMAP") }}
{{ $database := (index $parent.Values.hull.config.specific.components $component).database }}
{{ $databaseKey := "" }}
{{ if hasKey $database "endpoint" }}
{{ $databaseKey = $database.endpoint }}
{{ else }}
{{ $databaseKey = include "hull.vidispine.addon.library.get.endpoint.key" (dict "PARENT_CONTEXT" $parent "TYPE" "database") }}
{{ end }}
{{ $databaseHost := include "hull.vidispine.addon.library.get.endpoint.info" (dict "PARENT_CONTEXT" $parent "TYPE" "database" "INFO" "host" "ENDPOINT" $databaseKey) }}
{{ $databasePort := include "hull.vidispine.addon.library.get.endpoint.info" (dict "PARENT_CONTEXT" $parent "TYPE" "database" "INFO" "port" "ENDPOINT" $databaseKey) }}
{{ $endpointApplication := include "hull.vidispine.addon.library.get.endpoint.application" (dict "PARENT_CONTEXT" $parent "ENDPOINT" $databaseKey) }}
{{ $dbToolsDefaultVersion := $parent.Values.hull.config.general.data.installation.config.images.dbTools.tag }}
serviceAccountName: {{ $serviceAccountName }}
restartPolicy: {{ default "Never" (index . "RESTART_POLICY") }}
securityContext:
  runAsNonRoot: true
  runAsUser: 1001
initContainers:
{{ if $createScriptConfigMap }}
  copy-custom-scripts:
    image:
      repository: {{ dig "images" "dbTools" "repository" "vpms/dbtools" $parent.Values.hull.config.specific }}
      tag: {{ (dig "images" "dbTools" "tag" (dig "tags" "dbTools" $dbToolsDefaultVersion $parent.Values.hull.config.specific) $parent.Values.hull.config.specific) | toString | quote }}
    args:
    - "/bin/sh"
    - "-c"
    - "cp /configmap/* /custom-scripts"
    volumeMounts:
      script-configmap:
        name: script-configmap
        mountPath: /configmap
      custom-scripts:
        name: custom-scripts
        mountPath: /custom-scripts
  set-custom-script-permissions:
    enabled: false
    image:
      repository: {{ dig "images" "dbTools" "repository" "vpms/dbtools" $parent.Values.hull.config.specific }}
      tag: {{ (dig "images" "dbTools" "tag" (dig "tags" "dbTools" $dbToolsDefaultVersion $parent.Values.hull.config.specific) $parent.Values.hull.config.specific) | toString | quote }}
    args:
    - "/bin/sh"
    - "-c"
    - "chmod -R u+x /custom-scripts"
    volumeMounts:
      custom-scripts:
        name: custom-scripts
        mountPath: /custom-scripts
{{ end }}
  check-database-ready:
    image:
      repository: {{ dig "images" "dbTools" "repository" "vpms/dbtools" $parent.Values.hull.config.specific }}
      tag: {{ (dig "images" "dbTools" "tag" (dig "tags" "dbTools" $dbToolsDefaultVersion $parent.Values.hull.config.specific) $parent.Values.hull.config.specific) | toString | quote }}
    env:
      DBHOST:
        value: {{ $databaseHost }}
      DBPORT:
        value: {{ $databasePort | toString | quote }}
      DBTYPE:
        value: {{ $endpointApplication }}
      DBADMINUSER:
        valueFrom:
          secretKeyRef:
            name: auth
            key: AUTH_BASIC_DATABASE_ADMINUSERNAME
      DBADMINPASSWORD:
        valueFrom:
          secretKeyRef:
            name: auth
            key: AUTH_BASIC_DATABASE_ADMINPASSWORD
      DBUSERPOSTFIX:
        valueFrom:
          secretKeyRef:
            name: auth
            key: AUTH_BASIC_DATABASE_USERNAMESPOSTFIX
            optional: true
      DBNAME:
        valueFrom:
          secretKeyRef:
            name: "{{ $component }}"
            key: AUTH_BASIC_DATABASE_NAME
      DBUSER:
        valueFrom:
          secretKeyRef:
            name: "{{ $component }}"
            key: AUTH_BASIC_DATABASE_USERNAME
      DBPASSWORD:
        valueFrom:
          secretKeyRef:
            name: "{{ $component }}"
            key: AUTH_BASIC_DATABASE_PASSWORD
    args:
    - "/bin/sh"
    - "-c"
    - /scripts/check-database-server-ready.sh
containers:
{{ if (eq $type "create") }}
  create-database:
    args:
    - "/bin/sh"
    - "-c"
{{ if $createScriptConfigMap }}
    - /custom-scripts/create-database.sh
{{ else }}
    - /scripts/create-database.sh
{{ end }}
{{ if $createScriptConfigMap }}
    volumeMounts:
      custom-scripts:
        name: custom-scripts
        mountPath: /custom-scripts
{{ end }}
{{ end }}
{{ if (eq $type "reset") }}
  reset-database:
    args:
    - "/bin/sh"
    - "-c"
    - /scripts/reset-database.sh
{{ end }}
    image:
      repository: {{ dig "images" "dbTools" "repository" "vpms/dbtools" $parent.Values.hull.config.specific }}
      tag: {{ (dig "images" "dbTools" "tag" (dig "tags" "dbTools" $dbToolsDefaultVersion $parent.Values.hull.config.specific) $parent.Values.hull.config.specific) | toString | quote }}
    env:
      DBHOST:
        value: {{ $databaseHost }}
      DBPORT:
        value: {{ $databasePort | toString | quote }}
      DBTYPE:
        value: {{ $endpointApplication }}
      DBADMINUSER:
        valueFrom:
          secretKeyRef:
            name: auth
            key: AUTH_BASIC_DATABASE_ADMINUSERNAME
      DBADMINPASSWORD:
        valueFrom:
          secretKeyRef:
            name: auth
            key: AUTH_BASIC_DATABASE_ADMINPASSWORD
      DBUSERPOSTFIX:
        valueFrom:
          secretKeyRef:
            name: auth
            key: AUTH_BASIC_DATABASE_USERNAMESPOSTFIX
            optional: true
      DBNAME:
        valueFrom:
          secretKeyRef:
            name: "{{ $component }}"
            key: AUTH_BASIC_DATABASE_NAME
      DBUSER:
        valueFrom:
          secretKeyRef:
            name: "{{ $component }}"
            key: AUTH_BASIC_DATABASE_USERNAME
      DBPASSWORD:
        valueFrom:
          secretKeyRef:
            name: "{{ $component }}"
            key: AUTH_BASIC_DATABASE_PASSWORD
{{ if $createScriptConfigMap }}
volumes:
  script-configmap:
    configMap:
      name: {{ $createScriptConfigMap }}
      defaultMode: 0777
  custom-scripts:
    emptyDir: {}
{{ end }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.pod.volumes" }}
{{ $parent := (index . "PARENT_CONTEXT") }}
{{ $component := (index . "COMPONENT") }}
{{ $additionalSecrets := default "" (index . "SECRETS") }}
{{ $additionalConfigMaps := default "" (index . "CONFIGMAPS") }}
{{ $additionalEmptyDirs := default "" (index . "EMPTYDIRS") }}
{{ $additionalPvcs := default "" (index . "PVCS") }}
{{ $secrets := regexSplit "," ($additionalSecrets | trim) -1 }}
{{ $configmaps := regexSplit "," ($additionalConfigMaps | trim) -1 }}
{{ $emptydirs := regexSplit "," ($additionalEmptyDirs | trim) -1 }}
{{ $pvcs := regexSplit "," ($additionalPvcs | trim) -1 }}
{{ $secretMountsSpecified := false }}
{{ $configmapMountsSpecified := false }}
{{ if (ne nil (dig $component "mounts" "secret" nil $parent.Values.hull.config.specific.components)) }}
{{ $secretMountsSpecified = true }}
{{ end }}
{{ if (ne nil (dig "common" "mounts" "secret" nil $parent.Values.hull.config.specific.components)) }}
{{ $secretMountsSpecified = true }}
{{ end }}
{{ range $path, $_ := $parent.Files.Glob (printf "files/%s/mounts/%s/*" $component "secret") }}
{{ $secretMountsSpecified = true }}
{{ end }}
{{ range $path, $_ := $parent.Files.Glob (printf "files/common/mounts/%s/*" "secret") }}
{{ $secretMountsSpecified = true }}
{{ end }}
{{ if $secretMountsSpecified }}
secret:
  secret:
    defaultMode: 0777
    secretName: {{ $component }}
{{ end }}
{{ if (ne nil (dig $component "mounts" "configmap" nil $parent.Values.hull.config.specific.components)) }}
{{ $configmapMountsSpecified = true }}
{{ end }}
{{ if (ne nil (dig "common" "mounts" "configmap" nil $parent.Values.hull.config.specific.components)) }}
{{ $configmapMountsSpecified = true }}
{{ end }}
{{ range $path, $_ := $parent.Files.Glob (printf "files/%s/mounts/%s/*" $component "configmap") }}
{{ $configmapMountsSpecified = true }}
{{ end }}
{{ range $path, $_ := $parent.Files.Glob (printf "files/common/mounts/%s/*" "configmap") }}
{{ $configmapMountsSpecified = true }}
{{ end }}
{{ if $configmapMountsSpecified }}
configmap:
  configMap:
    defaultMode: 0777
    name: {{ $component }}
{{ end }}
certs:
  enabled: $parent.Values.hull.config.general.data.installation.config.customCaCertificates
  secret:
    secretName: "custom-ca-certificates"
{{ if $parent.Values.hull.config.general.data.installation.config.certificateSecrets }}
{{ range $secretKey, $secretData := $parent.Values.hull.config.general.data.installation.config.certificateSecrets }}
"certs-{{ $secretKey }}":
{ 
  "enabled": true,
  "secret": { "secretName": "{{ $secretData.secretName }}", "staticName": true }
},
{{ end }}
{{ end }}
etcssl:
  enabled: $parent.Values.hull.config.general.data.installation.config.customCaCertificates
  emptyDir: {}
{{ if $secrets }}
{{ range $secret := $secrets }}
{{ if (ne $secret "") }}
{{ $secret | trimPrefix "_HT^" }}:
  secret:
    secretName: {{ $secret | trimPrefix "_HT^" }}
{{ if (hasPrefix "_HT^" $secret) }}
    staticName: false
{{ else }}
    staticName: true
{{ end }}
{{ end }}
{{ end }}
{{ end }}
{{ if $configmaps }}
{{ range $configmap := $configmaps }}
{{ if (ne $configmap "") }}
{{ $configmap | trimPrefix "_HT^" }}:
  configMap:
    name: {{ $configmap | trimPrefix "_HT^" }}
{{ if (hasPrefix "_HT^" $configmap) }}
    staticName: false
{{ else }}
    staticName: true
{{ end }}
{{ end }}
{{ end }}
{{ end }}
{{ if $emptydirs }}
{{ range $emptydir := $emptydirs }}
{{ if (ne $emptydir "") }}
{{ $emptydir }}:
  emptyDir: {}
{{ end }}
{{ end }}
{{ end }}
{{ if $pvcs }}
{{ range $pvc := $pvcs }}
{{ if (ne $pvc "") }}
{{ $pvc | trimPrefix "_HT^" }}:
  persistentVolumeClaim:
    claimName: {{ $pvc | trimPrefix "_HT^" }}
{{ if (hasPrefix "_HT^" $pvc) }}
    staticName: false
{{ else }}
    staticName: true
{{ end }}
{{ end }}
{{ end }}
{{ end }}
{{ $extraVolumesSpecified := false }}
{{ if (ne nil (dig $component "extraVolumes" nil $parent.Values.hull.config.specific.components)) }}
{{ $extraVolumesSpecified = true }}
{{ end }}
{{ if (ne nil (dig "common" "extraVolumes" nil $parent.Values.hull.config.specific.components)) }}
{{ $extraVolumesSpecified = true }}
{{ end }}
{{ if $extraVolumesSpecified }}
{{ $componentValue := dig $component "extraVolumes" dict $parent.Values.hull.config.specific.components }}
{{ $commonValue := dig "common" "extraVolumes" dict $parent.Values.hull.config.specific.components }}
{{ $extraVolumes := merge $componentValue $commonValue }}
{{ range $evKey, $evValue := $extraVolumes }}
{{ $evKey }}:
{{ $evValue | toYaml | indent 2 }}
{{ end }}
{{ end }}
{{ end }}



{{ define "hull.vidispine.addon.library.component.pod.env" }}
{{ $parent := (index . "PARENT_CONTEXT") }}
{{ $component := (index . "COMPONENT") }}
{{ $fromSecrets := default "" (index . "FROM_SECRETS") }}
{{ $fromConfigmaps := default "" (index . "FROM_CONFIGMAPS") }}
{{ $secrets := regexSplit "," ($fromSecrets | trim) -1 }}
{{ if $secrets }}
{{ range $secretMapping := $secrets }}
{{ $secret := regexSplit "=" ($secretMapping | trim) -1}}
{{ if (ge (len $secret) 3) }}
'{{ index $secret 0 }}':
  valueFrom:
    secretKeyRef:
      name: '{{ index $secret 1 }}'
      key: '{{ index $secret 2 }}'
{{ if (ge (len $secret) 4) }}
      staticName: {{ index $secret 3 }}
{{ end }}
{{ if (eq (len $secret) 5) }}
      optional: {{ index $secret 4 }}
{{ end }}
{{ end }}
{{ end }}
{{ end }}
{{ $configmaps := regexSplit "," ($fromConfigmaps | trim) -1 }}
{{ if $configmaps }}
{{ range $configmapMapping := $configmaps }}
{{ $configmap := regexSplit "=" ($configmapMapping | trim) -1}}
{{ if (ge (len $configmap) 3) }}
'{{ index $configmap 0 }}':
  valueFrom:
    configMapKeyRef:
      name: '{{ index $configmap 1 }}'
      key: '{{ index $configmap 2 }}'
{{ if (ge (len $configmap) 4) }}
      staticName: {{ index $configmap 3 }}
{{ end }}
{{ if (eq (len $configmap) 5) }}
      optional: {{ index $configmap 4 }}
{{ end }}
{{ end }}
{{ end }}
{{ end }}
{{ $connectionstringsuffix := default "" (index . "CONNECTIONSTRINGSUFFIX") }}
{{ if (ne (include "hull.vidispine.addon.library.get.endpoint.key" (dict "PARENT_CONTEXT" $parent "TYPE" "index")) "" ) }}
'ELASTICSEARCH__USERNAME':
  valueFrom:
    secretKeyRef:
      name: auth
      key: AUTH_BASIC_INDEX_USERNAME
'ELASTICSEARCH__PASSWORD':
  valueFrom:
    secretKeyRef:
      name: auth
      key: AUTH_BASIC_INDEX_PASSWORD
{{ end }}
{{ if (index $parent.Values.hull.config.specific.components $component).auth }}
'CLIENTSECRET__CLIENTID':
  valueFrom:
    secretKeyRef:
      name: "auth"
      key:  "CLIENT_{{ regexReplaceAll "-" ($component | upper) "_" }}_ID"
'CLIENTSECRET__CLIENTSECRET':
  valueFrom:
    secretKeyRef:
      name: "auth"
      key:  "CLIENT_{{ regexReplaceAll "-" ($component | upper) "_" }}_SECRET"
{{ end }}
{{ if (index $parent.Values.hull.config.specific.components $component).database }}
'DBUSER':
  valueFrom:
    secretKeyRef:
      name: "{{ $component }}"
      key: AUTH_BASIC_DATABASE_USERNAME
      optional: true
'DBPASSWORD':
  valueFrom:
    secretKeyRef:
      name: "{{ $component }}"
      key: AUTH_BASIC_DATABASE_PASSWORD
      optional: true
'DBNAME':
  valueFrom:
    secretKeyRef:
      name: "{{ $component }}"
      key: AUTH_BASIC_DATABASE_NAME
      optional: true
'DBUSERPOSTFIX':
  valueFrom:
    secretKeyRef:
      name: auth
      key: AUTH_BASIC_DATABASE_USERNAMESPOSTFIX
      optional: true
'DBADMINUSER':
  valueFrom:
    secretKeyRef:
      name: auth
      key: AUTH_BASIC_DATABASE_ADMINUSERNAME
'DBADMINPASSWORD':
  valueFrom:
    secretKeyRef:
      name: auth
      key: AUTH_BASIC_DATABASE_ADMINPASSWORD
{{ if (hasKey (index $parent.Values.hull.config.specific.components $component).database "connectionStringEnvVarSuffix") }}
"CONNECTIONSTRINGS__{{ (index $parent.Values.hull.config.specific.components $component).database.connectionStringEnvVarSuffix }}":
{{ else }}
"CONNECTIONSTRINGS":
{{ end }}
  valueFrom:
    secretKeyRef:
      name: "{{ $component }}"
      key:  database-connectionString
{{ end }}
{{ if (eq (include "hull.vidispine.addon.library.get.endpoint.uri.exists" (dict "PARENT_CONTEXT" $parent "KEY" "rabbitmq" "URI" "amq")) "true") }}
'ENDPOINTS__RABBITMQCONNECTIONSTRING':
  valueFrom:
    secretKeyRef:
      name: "{{ $component }}"
      key: rabbitmq-connectionString
{{ end }}
{{ end }}



{{- define "hull.vidispine.addon.library.secret.name.vidispine.admin.user" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $suffix := default "" (index . "SUFFIX") -}}
{{- $namespace := $parent.Release.Namespace -}}
{{- $namespaceParts := regexSplit "-" $namespace -1 -}}
{{- $prefix := "" -}}
{{- if (gt (len $namespaceParts) 1) -}}
{{- $prefix = trimSuffix (printf "-%s" ($namespaceParts | last)) $namespace -}}
{{- else -}}
{{- $prefix = $namespace -}}
{{- end -}}
{{- printf "%s-vidispine-admin-user%s" $prefix $suffix -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.secret.data.lookup.key" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $secretName := (index . "SECRET_NAME") -}}
{{- $keyName := (index . "KEY_NAME") -}}
{{- $secret := lookup "v1" "Secret" $parent.Release.Namespace $secretName }}
{{- $value := dig "data" $keyName "" $secret | b64dec -}}
{{- if $value -}}
{{- $value -}}
{{- else -}}
""
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.reference" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $toLower := default false (index . "TO_LOWER") -}}
{{- $reference := default "" (index (include "hull.util.transformation.get" (dict "PARENT_CONTEXT" $parent "KEY" "key" "REFERENCE" (index . "REFERENCE")) | fromYaml) "key") -}}
{{- if $toLower -}}
{{- $reference | lower -}}
{{- else -}}
{{- $reference -}}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.reference.in" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $check := (index . "CHECK") -}}
{{- $caseSensitive := default false (index . "CASE_SENSITIVE") -}}
{{- $reference := include "hull.vidispine.addon.library.reference" (merge (dict "TO_LOWER" (not $caseSensitive)) .) -}}
{{- if (not $caseSensitive) -}}
{{- $check = $check | lower -}}
{{- end -}}
{{- $checks := regexSplit "," $check -1 -}}
{{- $result := false -}}
{{- range $checkValue := $checks -}}
{{- if (eq $reference ($checkValue | trim)) -}}
{{- $result = true -}}
{{- end -}}
{{- end -}}
{{- $result -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.reference.conditional.value" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $valueTrue := (index . "VALUE_TRUE") -}}
{{- $valueFalse := default "" (index . "VALUE_FALSE") -}}
{{- $reference := include "hull.vidispine.addon.library.reference" (merge (dict "TO_LOWER" false) .) -}}
{{- if $reference -}}
{{- $valueTrue -}}
{{- else -}}
{{- $valueFalse }}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.reference.in.conditional.value" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $check := (index . "CHECK") -}}
{{- $caseSensitive := default false (index . "CASE_SENSITIVE") -}}
{{- $valueTrue := (index . "VALUE_TRUE") -}}
{{- $valueFalse := default "" (index . "VALUE_FALSE") -}}
{{- $referenceIn := include "hull.vidispine.addon.library.reference.in" . -}}
{{- if $referenceIn -}}
{{- $valueTrue -}}
{{- else -}}
{{- $valueFalse }}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.reference.path" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $file := (index . "FILE") -}}
{{- $forceSubfolder := default false (index . "FORCE_SUBFOLDER") -}}
{{- $reference := include "hull.vidispine.addon.library.reference" . -}}
{{- if (ne $reference "") -}}
{{- printf "%s/%s" $reference $file -}}
{{- else -}}
{{- if not $forceSubfolder -}}
{{- printf "%s" $file -}}
{{- end -}}
{{- end -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.systemtype" -}}
{{- include "hull.vidispine.addon.library.reference" (merge (dict "REFERENCE" "hull.config.specific.systemType") .) -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.systemtype.in" -}}
{{- include "hull.vidispine.addon.library.reference.in" (merge (dict "REFERENCE" "hull.config.specific.systemType") .) -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.systemtype.in.conditional.value" -}}
{{- include "hull.vidispine.addon.library.reference.in.conditional.value" (merge (dict "REFERENCE" "hull.config.specific.systemType") .) -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.systemtype.path" -}}
{{- include "hull.vidispine.addon.library.reference.path" (merge (dict "REFERENCE" "hull.config.specific.systemType" "TO_LOWER" true) .) -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.memory.mebibytes" -}}
{{- $quantity := (index . "QUANTITY") | toString | trim -}}
{{- $label := default "memory size" (index . "LABEL") -}}
{{- $bytes := 0.0 -}}
{{- if (and (default false (index . "JAVA_SIZES")) (regexMatch `^[0-9]+[kKmMgGtT]?$` $quantity)) -}}
{{- $unit := regexFind `[kKmMgGtT]$` $quantity -}}
{{- $factors := dict "" 1.0 "k" 1024.0 "m" 1048576.0 "g" 1073741824.0 "t" 1099511627776.0 -}}
{{- $bytes = mulf (trimSuffix $unit $quantity | float64) (index $factors (lower $unit)) -}}
{{- else if (regexMatch `^([0-9]+(\.[0-9]*)?|\.[0-9]+)([eE][-+]?[0-9]+)?([KMGTPE]i|[kMGTPE])?$` $quantity) -}}
{{- $suffix := regexFind `([KMGTPE]i|[kMGTPE])$` $quantity -}}
{{- $factors := dict "" 1.0 "k" 1e3 "M" 1e6 "G" 1e9 "T" 1e12 "P" 1e15 "E" 1e18 "Ki" 1024.0 "Mi" 1048576.0 "Gi" 1073741824.0 "Ti" 1099511627776.0 "Pi" 1125899906842624.0 "Ei" 1152921504606846976.0 -}}
{{- $bytes = mulf (trimSuffix $suffix $quantity | float64) (index $factors $suffix) -}}
{{- else -}}
{{- fail (printf "%s: '%s' is not a memory size such as 8Gi or 8000Mi" $label $quantity) -}}
{{- end -}}
{{- divf $bytes 1048576.0 | floor | int64 -}}
{{- end -}}



{{- define "hull.vidispine.addon.library.java.heap" -}}
{{- $parent := (index . "PARENT_CONTEXT") -}}
{{- $objectType := (index . "OBJECT_TYPE") | default "" | toString | lower -}}
{{- $objectInstanceKey := (index . "OBJECT_INSTANCE_KEY") | default "" | toString -}}
{{- $container := (index . "CONTAINER") | default "" | toString -}}
{{- $containers := ternary "initContainers" "containers" (default false (index . "INIT_CONTAINER")) -}}
{{- $settings := default dict (index . "SETTINGS") -}}
{{- if (kindIs "string" $settings) -}}
{{- $path := $settings -}}
{{- $settings = $parent.Values -}}
{{- range $key := (splitList "." $path) -}}
{{- if (and (kindIs "map" $settings) (hasKey $settings $key)) -}}
{{- $settings = index $settings $key -}}
{{- else -}}
{{- $settings = "" -}}
{{- end -}}
{{- end -}}
{{- if not (kindIs "map" $settings) -}}
{{- fail (printf "hull.vidispine.addon.library.java.heap: SETTINGS %s is not a dictionary in the values" $path) -}}
{{- end -}}
{{- end -}}
{{- $heap := (index $settings "heap") | default "" | toString | trim -}}
{{- $maxRamPercentage := (index $settings "maxRamPercentage") | default "" | toString | trim -}}
{{- $matches := list -}}
{{- if $container -}}
{{- range $type, $instances := $parent.Values.hull.objects -}}
{{- if (and (kindIs "map" $instances) (or (eq $objectType "") (eq $type $objectType))) -}}
{{- range $instanceKey, $instance := $instances -}}
{{- if (and (kindIs "map" $instance) (not (hasPrefix "_HULL_" $instanceKey)) (or (eq $objectInstanceKey "") (eq $instanceKey $objectInstanceKey))) -}}
{{- $pod := index $instance "pod" -}}
{{- if (and (eq $type "cronjob") (kindIs "map" (index $instance "job"))) -}}
{{- $pod = index (index $instance "job") "pod" -}}
{{- end -}}
{{- if (and (kindIs "map" $pod) (kindIs "map" (index $pod $containers)) (kindIs "map" (index (index $pod $containers) $container))) -}}
{{- $matches = append $matches (dict "path" (printf "hull.objects.%s.%s%s.pod.%s.%s" $type $instanceKey (ternary ".job" "" (eq $type "cronjob")) $containers $container) "values" (index (index $pod $containers) $container)) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $where := printf "hull.objects.%s.%s.pod.%s.%s" (default "*" $objectType) (default "*" $objectInstanceKey) $containers (default "?" $container) -}}
{{- $containerValues := dict -}}
{{- if (eq (len $matches) 1) -}}
{{- $where = (first $matches).path -}}
{{- $containerValues = (first $matches).values -}}
{{- else if (gt (len $matches) 1) -}}
{{- $paths := list -}}
{{- range $match := $matches -}}
{{- $paths = append $paths $match.path -}}
{{- end -}}
{{- fail (printf "hull.vidispine.addon.library.java.heap: CONTAINER %s is ambiguous (%s), set OBJECT_TYPE and OBJECT_INSTANCE_KEY" $container (join ", " $paths)) -}}
{{- else if not (or $heap $maxRamPercentage) -}}
{{- fail (printf "hull.vidispine.addon.library.java.heap: no container found at %s" $where) -}}
{{- end -}}
{{- $node := $containerValues -}}
{{- range $key := (list "resources" "limits" "memory") -}}
{{- if (and (kindIs "map" $node) (hasKey $node $key)) -}}
{{- $node = index $node $key -}}
{{- else -}}
{{- $node = "" -}}
{{- end -}}
{{- end -}}
{{- $limit := "" -}}
{{- if not (or (kindIs "map" $node) (kindIs "slice" $node) (kindIs "invalid" $node)) -}}
{{- $limit = $node | toString | trim -}}
{{- end -}}
{{- $heapFromEnv := false -}}
{{- $env := index $containerValues "env" -}}
{{- range $variable := (list "JDK_JAVA_OPTIONS" "JAVA_TOOL_OPTIONS") -}}
{{- if (and (kindIs "map" $env) (hasKey $env $variable) (kindIs "map" (index $env $variable))) -}}
{{- if (regexMatch `-Xmx|-XX:MaxHeapSize=|-XX:MaxRAMPercentage=|-XX:MaxRAM=` ((index (index $env $variable) "value") | default "" | toString)) -}}
{{- $heapFromEnv = true -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if (hasPrefix "_HT" $limit) -}}
{{- fail (printf "hull.vidispine.addon.library.java.heap: %s.resources.limits.memory must be a literal value, not the transformation '%s'" $where $limit) -}}
{{- end -}}
{{- if $heapFromEnv -}}
{{- printf "-XX:+UseContainerSupport" -}}
{{- else if ne $heap "" -}}
{{- $heapMi := include "hull.vidispine.addon.library.memory.mebibytes" (dict "QUANTITY" $heap "JAVA_SIZES" true "LABEL" "heap") | int64 -}}
{{- if ne $limit "" -}}
{{- $limitMi := include "hull.vidispine.addon.library.memory.mebibytes" (dict "QUANTITY" $limit "LABEL" (printf "%s.resources.limits.memory" $where)) | int64 -}}
{{- if ge $heapMi $limitMi -}}
{{- fail (printf "hull.vidispine.addon.library.java.heap: heap %s is not below the memory limit %s of %s" $heap $limit $where) -}}
{{- end -}}
{{- end -}}
{{- printf "-Xmx%dm" $heapMi -}}
{{- else if ne $maxRamPercentage "" -}}
{{- printf "-XX:MaxRAMPercentage=%s" $maxRamPercentage -}}
{{- else if ne $limit "" -}}
{{- $limitMi := include "hull.vidispine.addon.library.memory.mebibytes" (dict "QUANTITY" $limit "LABEL" (printf "%s.resources.limits.memory" $where)) | float64 -}}
{{- $reserveMi := include "hull.vidispine.addon.library.memory.mebibytes" (dict "QUANTITY" ((index $settings "nativeReserve") | default "1Gi") "JAVA_SIZES" true "LABEL" "nativeReserve") | float64 -}}
{{- $maxPercentage := (index $settings "maxHeapPercentage") | default 75 | float64 -}}
{{- $minPercentage := (index $settings "minHeapPercentage") | default 50 | float64 -}}
{{- $heapMi := subf $limitMi $reserveMi -}}
{{- $heapMi = minf $heapMi (divf (mulf $limitMi $maxPercentage) 100.0) -}}
{{- $heapMi = maxf $heapMi (divf (mulf $limitMi $minPercentage) 100.0) -}}
{{- printf "-Xmx%dm" ($heapMi | floor | int64) -}}
{{- else -}}
{{- $defaultHeap := (index $settings "defaultHeap") | default "" | toString | trim -}}
{{- if eq $defaultHeap "" -}}
{{- fail (printf "hull.vidispine.addon.library.java.heap: %s has no memory limit and SETTINGS has no defaultHeap" $where) -}}
{{- end -}}
{{- printf "-Xmx%sm" (include "hull.vidispine.addon.library.memory.mebibytes" (dict "QUANTITY" $defaultHeap "JAVA_SIZES" true "LABEL" "defaultHeap")) -}}
{{- end -}}
{{- end -}}