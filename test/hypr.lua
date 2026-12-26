-- Loads the Hyprland config with a fake hl: every host file, and which monitor gets which workspace
local state = assert(io.popen("mktemp -d")):read("l")
os.execute("mkdir '" .. state .. "/workstation'")
local getenv = os.getenv
os.getenv = function(name)
  local fake = { XDG_STATE_HOME = state, HYPRLAND_INSTANCE_SIGNATURE = "commit_" .. os.time() .. "_1" }
  return fake[name] or getenv(name)
end

local anything
anything = setmetatable({}, {
  __index = function() return anything end,
  __call = function() return anything end,
})

local connected, bound = {}, {}
local function fake_hl()
  bound = {}
  return setmetatable({
    get_monitors = function() return connected end,
    get_active_monitor = function() return connected[1] end,
    get_active_workspace = function() return nil end,
    get_workspace = function() return nil end,
    get_windows = function() return {} end,
    workspace_rule = function(rule)
      bound[tonumber(rule.workspace)] = rule.monitor
      return { is_enabled = function() return rule.enabled ~= false end, set_enabled = function() end }
    end,
  }, { __index = function() return anything end })
end

local config = ".config/hypr/"
local builtin = {}
for name in pairs(package.loaded) do
  builtin[name] = true
end
package.path = config .. "?.lua"

local function reload()
  for name in pairs(package.loaded) do
    if not builtin[name] then
      package.loaded[name] = nil
    end
  end
  hl = fake_hl()
end

local function monitor(name, x)
  return { name = name, description = "Screen " .. name, x = x, y = 0, is_mirror = false }
end

local function owners(monitors, saved)
  local file = assert(io.open(state .. "/workstation/monitor-workspaces", "w"))
  file:write(saved or "")
  file:close()
  connected = monitors
  reload()
  require("monitors").bind_workspaces()
  return table.concat(bound, " ")
end

local failures = 0
local function test(name, run)
  local ok, problem = xpcall(run, debug.traceback)
  if not ok then
    failures = failures + 1
    print(name .. ": " .. problem)
  end
end

local function expect(actual, expected)
  if actual ~= expected then
    error("expected '" .. expected .. "', got '" .. actual .. "'", 2)
  end
end

connected = { monitor("A", 0) }
test("hyprland.lua", function()
  reload()
  dofile(config .. "hyprland.lua")
end)
for host in assert(io.popen("ls " .. config .. "hosts/*.lua")):lines() do
  test(host, function()
    reload()
    dofile(host)
    require("monitors").start()
  end)
end

local a, b, c = monitor("A", 0), monitor("B", 1920), monitor("C", 3840)
test("one monitor gets every workspace", function()
  expect(owners({ a }), "A A A A A A A A A")
end)
test("one workspace per monitor, the last one the rest", function()
  expect(owners({ c, a, b }), "A B C C C C C C C")
end)
test("a moved workspace stays on its saved monitor", function()
  expect(owners({ a, b }, "5 Screen A\n"), "A B B B A B B B B")
end)
test("a workspace of a disconnected monitor falls back to the default", function()
  expect(owners({ a, b }, "5 Screen C\n"), "A B B B B B B B B")
end)
test("a monitor never ends up without a workspace", function()
  expect(owners({ a, b }, "1 Screen B\n"), "B B B B B B B B A")
end)

os.execute("rm -r '" .. state .. "'")
os.exit(failures == 0)
