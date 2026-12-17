def settings:
  if length == 1 and (.[0] | type) == "object" then .[0]
  else error("Expected one T3 settings object") end;

def scalar:
  if type == "object" or type == "array" then error("Expected a scalar T3 preference")
  else . end;

def model_key: . == "defaultModelSelection" or . == "textGenerationModelSelection";
def effort: .id == "effort" or .id == "reasoningEffort";

def model_preference:
  [.options[]? | select(effort) | {id, value: (.value | scalar)}] as $options |
  {instanceId: (.instanceId | scalar), model: (.model | scalar)} +
  (if $options == [] then {} else { $options } end);

def preferences($keys):
  with_entries(
    select(.key as $key | $keys | has($key)) |
    if .key | model_key then .value |= model_preference
    elif .key == "favorites" then
      .value |= map({provider: (.provider | scalar), model: (.model | scalar)})
    elif (.value | type == "object") and ($keys[.key] | type == "object") then
      .key as $key | .value |= with_entries(
        select(.key as $field | $keys[$key] | has($field)) | .value |= scalar
      )
    else .value |= scalar end
  );

def merge_model($local):
  if .instanceId != $local.instanceId then .
  else
    ((.options // []) + [$local.options[]? | select(effort | not)]) as $options |
    ($local + .) | if $options == [] then del(.options) else .options = $options end
  end;

def install($keys; $prefs):
  . as $local |
  with_entries(select(.key as $key | $keys | has($key) | not)) +
  ($prefs | with_entries(
    .key as $key |
    if $key | model_key then .value |= merge_model($local[$key])
    elif $key == "favorites" then
      .value |= map(. as $favorite |
        first($local.favorites[]? | select(.provider == $favorite.provider and .model == $favorite.model)) // $favorite)
    elif .value | type == "object" then .value = ($local[$key] + .value)
    else . end
  ));

($base | settings) as $keys |
settings |
if $mode == "install" then install($keys; $prefs | settings)
else preferences($keys) end
