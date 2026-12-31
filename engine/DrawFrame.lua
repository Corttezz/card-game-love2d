local DrawFrame = { id = 0, live = false }

DrawFrame.STALE = 0.1

function DrawFrame.begin()
    DrawFrame.id = DrawFrame.id + 1
    DrawFrame.live = true
end

function DrawFrame.finish()
    DrawFrame.live = false
end

function DrawFrame.fresh(id, stamp)
    if DrawFrame.live and id == DrawFrame.id then return true end
    return (love.timer.getTime() - stamp) < DrawFrame.STALE
end

return DrawFrame
