-- net.lua : a thin wrapper around MacroQuest's "actors" (messages between scripts on characters of the same PC). Copied from dpsparser,
-- with its own mailbox names (dpso_driver on the main script, dpso_helper on each bot) so it never mixes with dpsparser.
-- Everything here is guarded: if actors are missing or fail, the caller gets nil and a reason, never an error.
local N = {}
N.DRIVER = 'dbw_driver'
N.HELPER = 'dbw_helper'

function N.load()
  local ok, a = pcall(require, 'actors')
  if ok and type(a) == 'table' and a.register then return a end
  return nil
end

-- handler(content, message); returns an object with send / toToon / toDrivers / close, or nil and the reason
function N.open(actors, mailbox, handler, onError)
  if not actors then return nil, 'the actors module is not available in this MacroQuest, so scripts on other characters cannot be reached' end
  local ok, box = pcall(actors.register, mailbox, function(message)
    local content = message and message.content
    if type(content) ~= 'table' then return end
    local ok2, err = pcall(handler, content, message)
    if not ok2 and onError then onError(err) end
  end)
  if not ok or not box then return nil, 'could not register the mailbox "' .. mailbox .. '": ' .. tostring(box) end
  local o = { box = box, mailbox = mailbox }
  function o:send(address, payload) return pcall(self.box.send, self.box, address, payload) end
  function o:toToon(character, mailbox2, payload) return self:send({ character = character, mailbox = mailbox2 }, payload) end
  function o:toDrivers(payload) return self:send({ mailbox = N.DRIVER }, payload) end
  function o:close() pcall(self.box.unregister, self.box) end
  return o
end

return N

