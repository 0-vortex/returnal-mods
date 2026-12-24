-- srk_nemesis: Nemesis' platform splits in phase 2, without any UE4SS call (RESEARCH.md, R46).
-- The floor of Nemesis' arena is three floor pieces, each carried by an unseen holder; at the start of
-- phase 2 the game moves the holders apart. A holder destroys itself 3 seconds after its floor piece ends
-- play. The game means a destroyed piece, but every actor of a room ends play whenever the room is hidden.
-- So when the arena is hidden and shown again within 3 seconds, the holders go, and the platform stays
-- whole. The cure is to stop the holders listening to their pieces.

local Nemesis = {}

Nemesis.ROOM = "CI_Boss_00"
Nemesis.HOLDER = "BP_JudgeBoss_BigPlatform_C"
Nemesis.PIECE = "BP_JudgeBoss_FloatingPlatform_C" -- the arena has others; those of the platform have the tag
Nemesis.TAG = "BigPlatformBind" -- the game finds the pieces to listen to by the same tag
Nemesis.COUNT = 3

-- Whether a room is the arena, by its name as the game's map gives it.
function Nemesis.IsArena(RoomName)
    return RoomName == Nemesis.ROOM
end

-- Stops every holder listening to every floor piece, with Unbind(Holder, Piece), the game's own function.
-- One that fails doesn't stop the others. Returns what went wrong, or nil.
function Nemesis.Release(Holders, Pieces, Unbind)
    local Failure = nil
    for _, Holder in ipairs(Holders) do
        for _, Piece in ipairs(Pieces) do
            local Ok, Err = pcall(Unbind, Holder, Piece)
            if not Ok then Failure = "the game's unbind failed: " .. tostring(Err) end
        end
    end
    if Failure then return Failure end
    if #Holders < Nemesis.COUNT then
        return string.format("only %d of %d platform holders %s left, so the platform will not split in phase 2",
            #Holders, Nemesis.COUNT, #Holders == 1 and "is" or "are")
    end
    if #Pieces < Nemesis.COUNT then
        return string.format("only %d of %d floor pieces were found", #Pieces, Nemesis.COUNT)
    end
    return nil
end

-- The platform as srk_status shows it, from the number of holders and floor pieces that exist now. The
-- pieces outlive the holders, so pieces without holders are the game's bug.
function Nemesis.Now(Holders, Pieces)
    if Holders == 0 and Pieces == 0 then return "the arena is not loaded" end
    return string.format("%d of %d platform holders", Holders, Nemesis.COUNT)
        .. (Holders < Nemesis.COUNT and ", so the platform will not split in phase 2" or "")
end

return Nemesis
