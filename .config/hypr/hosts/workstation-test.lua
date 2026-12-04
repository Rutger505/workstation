-- test/vm guest; VM_SCREENS > 1 adds Virtual-2.., one per host monitor, left to right
require("monitors").set({
  { output = "Virtual-1", mode = "preferred", position = "auto-right", scale = 1 },
  { output = "Virtual-2", mode = "preferred", position = "auto-right", scale = 1 },
  { output = "Virtual-3", mode = "preferred", position = "auto-right", scale = 1 },
})
