plugin = {}

local PLUGIN_NAME = "Alpine APK"
local PLUGIN_VERSION = "0.1.0"
local REQUIRED_BINARY = "apk"
local INSTALLED_DATABASE_PATH = "lib/apk/db/installed"
local READ_ENV_PREFIX = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C"

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function lower(value)
    return tostring(value or ""):lower()
end

local function non_empty(value)
    local cleaned = trim(value)
    if cleaned == "" then
        return nil
    end
    return cleaned
end

local function shell_quote(value)
    return "'" .. tostring(value or ""):gsub("'", "'\\''") .. "'"
end

local function join_quoted(values)
    local parts = {}
    for _, value in ipairs(values or {}) do
        local cleaned = trim(value)
        if cleaned ~= "" then
            parts[#parts + 1] = shell_quote(cleaned)
        end
    end
    return table.concat(parts, " ")
end

local function split_lines(value)
    local lines = {}
    for line in tostring(value or ""):gsub("\r\n", "\n"):gmatch("([^\n]*)\n?") do
        if line == "" and #lines > 0 and lines[#lines] == nil then
            break
        end
        lines[#lines + 1] = line:gsub("\r$", "")
        if #line == 0 and #lines > 1 and lines[#lines - 1] == "" then
            -- keep intentional blank lines; break only when iterator reaches synthetic tail
        end
    end

    if #lines > 0 and lines[#lines] == "" then
        table.remove(lines, #lines)
    end

    return lines
end

local function append_unique(target, value)
    local cleaned = trim(value)
    if cleaned == "" then
        return
    end

    for _, existing in ipairs(target or {}) do
        if existing == cleaned then
            return
        end
    end

    target[#target + 1] = cleaned
end

local function get_field(value, key)
    local value_type = type(value)
    if value_type ~= "table" and value_type ~= "userdata" then
        return nil
    end

    local ok, result = pcall(function()
        return value[key]
    end)
    if ok then
        return result
    end

    return nil
end

local function shallow_copy(value)
    local copy = {}
    for key, item in pairs(value or {}) do
        copy[key] = item
    end
    return copy
end

local function merge_extra_fields(left, right)
    local merged = shallow_copy(type(left) == "table" and left or {})
    for key, value in pairs(type(right) == "table" and right or {}) do
        merged[key] = value
    end
    if next(merged) == nil then
        return nil
    end
    return merged
end

local function emit_event(context, name, payload)
    if context == nil or context.events == nil then
        return
    end

    local fn = context.events[name]
    if type(fn) == "function" then
        fn(payload)
    end
end

local function begin_step(context, label)
    if context == nil or context.tx == nil then
        return
    end

    local fn = context.tx.begin_step
    if type(fn) == "function" then
        fn(label)
    end
end

local function tx_success(context)
    if context == nil or context.tx == nil then
        return
    end

    local fn = context.tx.success
    if type(fn) == "function" then
        fn()
    end
end

local function tx_failed(context, message)
    if context == nil or context.tx == nil then
        return
    end

    local fn = context.tx.failed
    if type(fn) == "function" then
        fn(message)
    end
end

local function log_warn(context, message)
    if context == nil or context.log == nil then
        return
    end

    local fn = context.log.warn
    if type(fn) == "function" then
        fn(message)
    end
end

local function normalize_result(result)
    local value_type = type(result)
    if value_type == "table" then
        return result
    end

    if value_type == "userdata" then
        local normalized = {}
        for _, key in ipairs({ "success", "ok", "exitCode", "exit_code", "code", "status", "stdout", "stdoutText", "stderr", "stderrText" }) do
            local ok, value = pcall(function()
                return result[key]
            end)
            if ok and value ~= nil then
                normalized[key] = value
            end
        end

        if normalized.stdout == nil then
            normalized.stdout = normalized.stdoutText or ""
        end
        if normalized.stderr == nil then
            normalized.stderr = normalized.stderrText or ""
        end
        if normalized.exitCode == nil then
            normalized.exitCode = normalized.exit_code or normalized.code or normalized.status
        end
        if normalized.success == nil and normalized.ok ~= nil then
            normalized.success = normalized.ok
        end
        if normalized.success == nil and normalized.exitCode ~= nil then
            normalized.success = normalized.exitCode == 0
        end
        return normalized
    end

    return {
        success = false,
        exitCode = 1,
        stdout = "",
        stderr = "command execution failed",
    }
end

local function is_command_success(result)
    if type(result) ~= "table" then
        return false
    end
    if result.success == true then
        return true
    end

    local exit_code = result.exitCode or result.exit_code or result.code or result.status
    return exit_code == 0
end

local function run_command(context, command)
    local result = nil
    if context ~= nil and context.exec ~= nil and type(context.exec.run) == "function" then
        result = context.exec.run(command)
    else
        result = reqpack.exec.run(command)
    end
    return normalize_result(result)
end

local function command_exists(binary, context)
    return is_command_success(run_command(context, "command -v " .. shell_quote(binary) .. " >/dev/null 2>&1"))
end

local function build_read_command(arguments)
    return READ_ENV_PREFIX .. " " .. REQUIRED_BINARY .. " " .. arguments
end

local function is_effective_root(context)
    local result = run_command(context, "id -u")
    return is_command_success(result) and trim(result.stdout) == "0"
end

local function select_write_prefix(context)
    if is_effective_root(context) then
        return ""
    end

    if command_exists("doas", context) then
        local probe = run_command(context, "doas -n " .. REQUIRED_BINARY .. " version >/dev/null 2>&1")
        if is_command_success(probe) then
            return "doas -n "
        end
    end

    if command_exists("sudo", context) then
        local probe = run_command(context, "sudo -n " .. REQUIRED_BINARY .. " version >/dev/null 2>&1")
        if is_command_success(probe) then
            return "sudo -n "
        end
    end

    return nil, "apk write action requires root, doas -n, or sudo -n"
end

local function run_write_command(context, prefix, arguments)
    return run_command(context, prefix .. REQUIRED_BINARY .. " " .. arguments)
end

local function package_name(package)
    local name = get_field(package, "name")
    if name ~= nil then
        return trim(name)
    end
    return trim(package)
end

local function package_version(package)
    local version = get_field(package, "version")
    if version ~= nil then
        return trim(version)
    end
    return ""
end

local function package_action(package)
    local action = get_field(package, "action")
    if action ~= nil then
        return lower(trim(action))
    end
    return ""
end

local function has_constraint_syntax(value)
    local cleaned = trim(value)
    if cleaned == "" then
        return false
    end
    if cleaned:sub(1, 1) == "!" then
        return true
    end

    return cleaned:find("@", 1, true) ~= nil
        or cleaned:find("<", 1, true) ~= nil
        or cleaned:find(">", 1, true) ~= nil
        or cleaned:find("=", 1, true) ~= nil
        or cleaned:find("~", 1, true) ~= nil
end

local function normalize_package_name(value)
    local cleaned = trim(value)
    if cleaned == "" then
        return ""
    end

    if cleaned:sub(1, 1) == "!" then
        cleaned = cleaned:sub(2)
    end

    local cut_index = #cleaned + 1
    for _, token in ipairs({ "@", "<", ">", "=", "~" }) do
        local index = cleaned:find(token, 1, true)
        if index ~= nil and index < cut_index then
            cut_index = index
        end
    end

    if cut_index <= #cleaned then
        cleaned = cleaned:sub(1, cut_index - 1)
    end

    return trim(cleaned)
end

local function build_install_spec(package)
    local name = package_name(package)
    local version = package_version(package)
    if name == "" then
        return nil
    end
    if has_constraint_syntax(name) then
        return name
    end
    if version ~= "" then
        return name .. "=" .. version
    end
    return name
end

local function split_package_token(token)
    local cleaned = trim(token)
    if cleaned == "" then
        return nil, nil
    end

    local version_start = nil
    local search_from = 1
    while true do
        local index = cleaned:find("%-%d", search_from)
        if index == nil then
            break
        end
        version_start = index
        search_from = index + 1
    end

    if version_start ~= nil then
        return cleaned:sub(1, version_start - 1), cleaned:sub(version_start + 1)
    end

    local fallback = cleaned:match("^.*()%-")
    if fallback ~= nil then
        return cleaned:sub(1, fallback - 1), cleaned:sub(fallback + 1)
    end

    return cleaned, ""
end

local function join_paragraphs(lines)
    local paragraphs = {}
    local current = {}

    for _, raw_line in ipairs(lines or {}) do
        local line = trim(raw_line)
        if line == "" then
            if #current > 0 then
                paragraphs[#paragraphs + 1] = table.concat(current, " ")
                current = {}
            end
        else
            current[#current + 1] = line
        end
    end

    if #current > 0 then
        paragraphs[#paragraphs + 1] = table.concat(current, " ")
    end

    return table.concat(paragraphs, "\n\n")
end

local function collect_nonempty_lines(lines)
    local items = {}
    for _, raw_line in ipairs(lines or {}) do
        local line = trim(raw_line)
        if line ~= "" then
            items[#items + 1] = line
        end
    end
    return items
end

local function first_nonempty_line(lines)
    for _, line in ipairs(collect_nonempty_lines(lines)) do
        return line
    end
    return nil
end

local function first_paragraph(value)
    local text = trim(value)
    if text == "" then
        return nil
    end
    return text:match("^([^\n]+)") or text
end

local function parse_installed_like_row(line)
    local package_token, architecture, origin, license, status_text = trim(line):match("^(%S+)%s+(%S+)%s+%{(.-)%}%s+%((.-)%)%s+%[(.-)%]%s*$")
    if package_token == nil then
        return nil
    end

    local name, parsed_version = split_package_token(package_token)
    if name == nil or trim(name) == "" then
        return nil
    end

    local item = {
        name = name,
        packageId = name,
        version = trim(parsed_version or ""),
        architecture = non_empty(architecture),
        license = non_empty(license),
        installed = true,
        status = "installed",
        type = "package",
        packageType = "apk",
    }

    local extra_fields = {}
    if non_empty(origin) ~= nil then
        extra_fields.origin = trim(origin)
    end
    item.extraFields = merge_extra_fields(nil, extra_fields)

    local cleaned_status = trim(status_text)
    local current_token = cleaned_status:match("^upgradable from:%s*(%S+)%s*$")
    if current_token ~= nil then
        local current_name, current_version = split_package_token(current_token)
        item.latestVersion = item.version
        item.version = current_version ~= nil and trim(current_version) ~= "" and trim(current_version) or trim(current_token)
        if current_name ~= nil and trim(current_name) ~= "" then
            item.name = trim(current_name)
            item.packageId = trim(current_name)
        end
        item.status = "upgradable"
    elseif cleaned_status ~= "" then
        item.status = lower(cleaned_status)
    end

    return item
end

local function parse_list_output(output)
    local items = {}
    for _, raw_line in ipairs(split_lines(output)) do
        local item = parse_installed_like_row(raw_line)
        if item ~= nil then
            items[#items + 1] = item
        end
    end
    return items
end

local function parse_search_row(line)
    local cleaned = trim(line)
    if cleaned == "" then
        return nil
    end

    local package_token, description = cleaned:match("^(%S+)%s+%-%s*(.*)$")
    if package_token == nil then
        package_token = cleaned
        description = ""
    end

    local name, version = split_package_token(package_token)
    if name == nil or trim(name) == "" then
        return nil
    end

    local item = {
        name = name,
        packageId = name,
        version = trim(version or ""),
        installed = false,
        status = "available",
        type = "package",
        packageType = "apk",
    }

    local cleaned_description = non_empty(description)
    if cleaned_description ~= nil then
        item.summary = cleaned_description
        item.description = cleaned_description
    end

    return item
end

local function parse_search_output(output)
    local items = {}
    for _, raw_line in ipairs(split_lines(output)) do
        local item = parse_search_row(raw_line)
        if item ~= nil then
            items[#items + 1] = item
        end
    end
    return items
end

local function parse_info_output(output)
    local parsed = {
        packageToken = nil,
        name = nil,
        version = nil,
        blocks = {},
    }

    local current_field = nil
    local current_lines = {}

    local function commit_block()
        if current_field ~= nil then
            parsed.blocks[current_field] = current_lines
            current_field = nil
            current_lines = {}
        end
    end

    for _, raw_line in ipairs(split_lines(output)) do
        local trimmed_line = trim(raw_line)
        local package_token, field = trimmed_line:match("^(%S+)%s+([%a][%a%s%-]-):$")
        if package_token ~= nil and field ~= nil then
            commit_block()
            parsed.packageToken = parsed.packageToken or package_token
            if parsed.name == nil then
                parsed.name, parsed.version = split_package_token(package_token)
            end
            current_field = lower(trim(field))
            current_lines = {}
        elseif current_field ~= nil then
            current_lines[#current_lines + 1] = raw_line
        end
    end

    commit_block()
    return parsed
end

local function parse_policy_output(output)
    local repositories = {}
    local versions = {}
    local current_entry = nil

    for _, raw_line in ipairs(split_lines(output)) do
        local line = trim(raw_line)
        if line ~= "" and not line:match("policy:$") then
            local version = line:match("^(%S+):$")
            if version ~= nil then
                current_entry = {
                    version = version,
                    sources = {},
                }
                versions[#versions + 1] = current_entry
            elseif current_entry ~= nil then
                current_entry.sources[#current_entry.sources + 1] = line
                if line ~= INSTALLED_DATABASE_PATH then
                    append_unique(repositories, line)
                end
            end
        end
    end

    local installed_version = nil
    local installed_repository = nil
    for _, entry in ipairs(versions) do
        local saw_installed = false
        local repository = nil
        for _, source in ipairs(entry.sources) do
            if source == INSTALLED_DATABASE_PATH then
                saw_installed = true
            elseif repository == nil then
                repository = source
            end
        end

        if saw_installed then
            installed_version = entry.version
            installed_repository = repository
        end
    end

    return {
        repositories = repositories,
        versions = versions,
        latestVersion = #versions > 0 and versions[#versions].version or nil,
        installedVersion = installed_version,
        installedRepository = installed_repository,
    }
end

local function build_info_item(query_name, info_data, policy_data, installed)
    local normalized_query = normalize_package_name(query_name)
    local name = non_empty(info_data.name) or non_empty(normalized_query)
    if name == nil then
        return {}
    end

    local item = {
        name = name,
        packageId = name,
        version = non_empty(info_data.version) or non_empty(policy_data.installedVersion) or non_empty(policy_data.latestVersion) or "",
        installed = installed,
        status = installed and "installed" or "available",
        type = "package",
        packageType = "apk",
    }

    local description = join_paragraphs(info_data.blocks.description)
    if description ~= "" then
        item.description = description
        item.summary = first_paragraph(description)
    end

    local homepage = first_nonempty_line(info_data.blocks.webpage)
    if homepage ~= nil then
        item.homepage = homepage
    end

    local license = first_nonempty_line(info_data.blocks.license)
    if license ~= nil then
        item.license = license
    end

    local installed_size = first_nonempty_line(info_data.blocks["installed size"])
    if installed_size ~= nil then
        item.installedSize = installed_size
        item.size = installed_size
    end

    item.repository = non_empty(policy_data.installedRepository) or (#policy_data.repositories > 0 and policy_data.repositories[1] or nil)

    local depends = collect_nonempty_lines(info_data.blocks["depends on"])
    local rdepends = collect_nonempty_lines(info_data.blocks["required by"])
    local origins = collect_nonempty_lines(info_data.blocks.origin)

    if non_empty(policy_data.latestVersion) ~= nil and policy_data.latestVersion ~= item.version then
        item.latestVersion = policy_data.latestVersion
    end

    local extra_fields = nil
    if #origins > 0 then
        extra_fields = merge_extra_fields(extra_fields, { origin = origins[1] })
    end
    if #policy_data.repositories > 0 then
        extra_fields = merge_extra_fields(extra_fields, { repositories = policy_data.repositories })
    end
    if #depends > 0 then
        extra_fields = merge_extra_fields(extra_fields, { depends = depends })
    end
    if #rdepends > 0 then
        extra_fields = merge_extra_fields(extra_fields, { rdepends = rdepends })
    end
    item.extraFields = extra_fields

    local has_content = installed
        or non_empty(item.version) ~= nil
        or non_empty(item.description) ~= nil
        or non_empty(item.repository) ~= nil
        or non_empty(item.homepage) ~= nil
        or non_empty(item.license) ~= nil
        or item.extraFields ~= nil

    if not has_content then
        return {}
    end

    return item
end

local function empty_result(context, event_name)
    local items = {}
    emit_event(context, event_name, items)
    return items
end

local function query_installed_items(context)
    local result = run_command(context, build_read_command("list --installed"))
    if not is_command_success(result) then
        return nil
    end
    return parse_list_output(result.stdout)
end

local function query_outdated_items(context)
    local result = run_command(context, build_read_command("list --upgradable"))
    if not is_command_success(result) then
        return nil
    end
    return parse_list_output(result.stdout)
end

local function query_search_items(context, prompt)
    local query = trim(prompt)
    if query == "" then
        return {}
    end

    local result = run_command(context, build_read_command("search -v --description -- " .. shell_quote(query)))
    if not is_command_success(result) then
        return nil
    end

    return parse_search_output(result.stdout)
end

local function query_info_item(context, name)
    local query = normalize_package_name(name)
    if query == "" then
        return {}
    end

    local info_result = run_command(context, build_read_command("info -a -- " .. shell_quote(query)))
    local policy_result = run_command(context, build_read_command("policy -- " .. shell_quote(query)))
    local installed_result = run_command(context, build_read_command("info -e -- " .. shell_quote(query) .. " >/dev/null 2>&1"))

    if not is_command_success(info_result) and not is_command_success(policy_result) and not is_command_success(installed_result) then
        return {}
    end

    local info_data = is_command_success(info_result) and parse_info_output(info_result.stdout) or { name = query, version = nil, blocks = {} }
    local policy_data = is_command_success(policy_result) and parse_policy_output(policy_result.stdout) or {
        repositories = {},
        versions = {},
        latestVersion = nil,
        installedVersion = nil,
        installedRepository = nil,
    }

    return build_info_item(query, info_data, policy_data, is_command_success(installed_result))
end

local function installed_lookup(context)
    local items = query_installed_items(context)
    if items == nil then
        return nil
    end

    local lookup = {}
    for _, item in ipairs(items) do
        lookup[item.name] = item
    end
    return lookup
end

local function upgradable_lookup(context)
    local items = query_outdated_items(context)
    if items == nil then
        return nil
    end

    local lookup = {}
    for _, item in ipairs(items) do
        lookup[item.name] = item
    end
    return lookup
end

local function collect_install_specs(packages)
    local specs = {}
    for _, package in ipairs(packages or {}) do
        local spec = build_install_spec(package)
        if spec ~= nil and trim(spec) ~= "" then
            specs[#specs + 1] = spec
        end
    end
    return specs
end

local function collect_package_names(packages)
    local names = {}
    for _, package in ipairs(packages or {}) do
        local name = normalize_package_name(package_name(package))
        if name ~= "" then
            names[#names + 1] = name
        end
    end
    return names
end

local function find_search_match(items, name, version)
    local wanted_name = trim(name)
    local wanted_version = trim(version)
    local fallback = nil

    for _, item in ipairs(items or {}) do
        if trim(item.name) == wanted_name then
            if wanted_version == "" or trim(item.version) == wanted_version then
                return item
            end
            if fallback == nil then
                fallback = item
            end
        end
    end

    return fallback
end

plugin.fileExtensions = { ".apk" }

function plugin.getName()
    return PLUGIN_NAME
end

function plugin.getVersion()
    return PLUGIN_VERSION
end

function plugin.getRequirements()
    return {}
end

function plugin.getCategories()
    return { "Alpine", "Linux", "Package Manager" }
end

function plugin.getMissingPackages(packages)
    local installed = installed_lookup(nil)
    local upgradable = upgradable_lookup(nil)
    if installed == nil or upgradable == nil then
        local passthrough = {}
        for _, package in ipairs(packages or {}) do
            passthrough[#passthrough + 1] = package
        end
        return passthrough
    end

    local missing = {}
    for _, package in ipairs(packages or {}) do
        local action = package_action(package)
        local raw_name = package_name(package)
        local normalized_name = normalize_package_name(raw_name)

        if normalized_name ~= "" then
            if action == "remove" then
                if installed[normalized_name] ~= nil then
                    missing[#missing + 1] = package
                end
            elseif action == "update" then
                if upgradable[normalized_name] ~= nil then
                    missing[#missing + 1] = package
                end
            elseif has_constraint_syntax(raw_name) then
                missing[#missing + 1] = package
            else
                local installed_item = installed[normalized_name]
                local requested_version = package_version(package)
                if installed_item == nil then
                    missing[#missing + 1] = package
                elseif requested_version ~= "" and trim(installed_item.version) ~= requested_version then
                    missing[#missing + 1] = package
                end
            end
        end
    end

    return missing
end

function plugin.install(context, packages)
    local specs = collect_install_specs(packages)
    if #specs == 0 then
        return true
    end

    local prefix, prefix_error = select_write_prefix(context)
    if prefix == nil then
        tx_failed(context, prefix_error)
        return false
    end

    begin_step(context, "install apk packages")
    local result = run_write_command(context, prefix, "add -- " .. join_quoted(specs))
    if not is_command_success(result) then
        tx_failed(context, "apk install failed")
        return false
    end

    emit_event(context, "installed", packages or {})
    tx_success(context)
    return true
end

function plugin.installLocal(context, path)
    local local_path = trim(path)
    if local_path == "" then
        tx_failed(context, "local apk path is required")
        return false
    end

    if not lower(local_path):match("%.apk$") then
        tx_failed(context, "installLocal only supports .apk files")
        return false
    end

    local prefix, prefix_error = select_write_prefix(context)
    if prefix == nil then
        tx_failed(context, prefix_error)
        return false
    end

    begin_step(context, "install local apk package")
    local result = run_write_command(context, prefix, "add --allow-untrusted -- " .. shell_quote(local_path))
    if not is_command_success(result) then
        tx_failed(context, "apk local install failed")
        return false
    end

    emit_event(context, "installed", { path = local_path, localTarget = true })
    tx_success(context)
    return true
end

function plugin.remove(context, packages)
    local names = collect_package_names(packages)
    if #names == 0 then
        return true
    end

    local prefix, prefix_error = select_write_prefix(context)
    if prefix == nil then
        tx_failed(context, prefix_error)
        return false
    end

    begin_step(context, "remove apk packages")
    local result = run_write_command(context, prefix, "del -- " .. join_quoted(names))
    if not is_command_success(result) then
        tx_failed(context, "apk remove failed")
        return false
    end

    emit_event(context, "deleted", packages or {})
    tx_success(context)
    return true
end

function plugin.update(context, packages)
    local prefix, prefix_error = select_write_prefix(context)
    if prefix == nil then
        tx_failed(context, prefix_error)
        return false
    end

    begin_step(context, "refresh apk package indexes")
    local refresh = run_write_command(context, prefix, "update")
    if not is_command_success(refresh) then
        tx_failed(context, "apk update failed")
        return false
    end

    local names = collect_package_names(packages)
    begin_step(context, #names > 0 and "update selected apk packages" or "upgrade installed apk packages")
    local command = #names > 0 and ("upgrade -- " .. join_quoted(names)) or "upgrade"
    local result = run_write_command(context, prefix, command)
    if not is_command_success(result) then
        tx_failed(context, "apk upgrade failed")
        return false
    end

    emit_event(context, "updated", #names > 0 and (packages or {}) or {})
    tx_success(context)
    return true
end

function plugin.list(context)
    local items = query_installed_items(context)
    if items == nil then
        log_warn(context, "apk list failed")
        return empty_result(context, "listed")
    end

    emit_event(context, "listed", items)
    return items
end

function plugin.outdated(context)
    local items = query_outdated_items(context)
    if items == nil then
        log_warn(context, "apk outdated check failed")
        return empty_result(context, "outdated")
    end

    emit_event(context, "outdated", items)
    return items
end

function plugin.search(context, prompt)
    local query = trim(prompt)
    if query == "" then
        return empty_result(context, "searched")
    end

    local items = query_search_items(context, query)
    if items == nil then
        return empty_result(context, "searched")
    end

    emit_event(context, "searched", items)
    return items
end

function plugin.info(context, name)
    local item = query_info_item(context, name)
    emit_event(context, "informed", item)
    return item
end

function plugin.resolvePackage(context, package)
    local normalized_name = normalize_package_name(package_name(package))
    if normalized_name == "" then
        return nil
    end

    local requested_version = package_version(package)
    local item = query_info_item(context, normalized_name)
    if type(item) == "table" and trim(item.name) ~= "" then
        if trim(item.version) == "" and requested_version ~= "" then
            item.version = requested_version
        end
        return item
    end

    local search_items = query_search_items(context, normalized_name)
    local resolved = find_search_match(search_items or {}, normalized_name, requested_version)
    if resolved ~= nil then
        return resolved
    end

    return nil
end

function plugin.getSecurityMetadata()
    return {
        role = "package-manager",
        capabilities = { "exec", "network" },
        ecosystemScopes = { "apk", "alpine" },
        writeScopes = {
            { kind = "system-package-paths" },
        },
        networkScopes = {
            { scheme = "https" },
            { scheme = "http" },
        },
        privilegeLevel = "sudo",
        osvEcosystem = "Alpine",
        purlType = "apk",
        versionTokenPattern = "[A-Za-z0-9._+~:-]+",
        versionCaseInsensitive = false,
    }
end

function plugin.init()
    return command_exists(REQUIRED_BINARY)
end

function plugin.shutdown()
    return true
end

return plugin
