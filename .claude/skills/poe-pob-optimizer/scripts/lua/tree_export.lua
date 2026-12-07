-- Run ON A REFERENCE BUILD: transplant.lua (trim to my points) then export the trimmed tree + every socketed jewel.
-- Writes <EXP_DIR>\treeout_<tag>.txt :  URL<TAB><tree url>  and  JEWEL<TAB><socketId><TAB><raw, \n escaped>
-- Set NO_TRANSPLANT=1 to export their tree untouched.
if os.getenv("NO_TRANSPLANT") ~= "1" then dofile(os.getenv("HL_DIR") .. "\\transplant.lua") end
local spec, itemsTab = build.spec, build.itemsTab
local f = io.open(os.getenv("EXP_DIR") .. "\\treeout_" .. os.getenv("EXP_TAG") .. ".txt", "wb")
f:write("URL\t" .. spec:EncodeURL("https://www.pathofexile.com/passive-skill-tree/") .. "\n")
for id, sock in pairs(itemsTab.sockets) do
  local it = itemsTab.items[sock.selItemId]
  if it and spec.allocNodes[id] then f:write("JEWEL\t" .. id .. "\t" .. it.raw:gsub("\r", ""):gsub("\n", "\\n") .. "\n") end
end
f:close()
log("EXPORTED", "treeout_" .. os.getenv("EXP_TAG") .. ".txt")
