sub init()
    m.frame = m.top.FindNode("frame")
    m.poster = m.top.FindNode("poster")
    m.title = m.top.FindNode("title")
    m.meta = m.top.FindNode("meta")
    m.cant = m.top.FindNode("cant")
    m.cantLbl = m.top.FindNode("cantLbl")
    m.eps = m.top.FindNode("eps")
    m.ring = m.top.FindNode("ring")
    m.airs = m.top.FindNode("airs")
    m.airsBg = m.top.FindNode("airsBg")
    m.airs.font = MakeFont("Oswald-Bold.ttf", 20)
    m.title.font = MakeFont("Oswald-Bold.ttf", 26)
    m.meta.font = MakeFont("Oswald-Regular.ttf", 22)
    m.cantLbl.font = MakeFont("Oswald-Bold.ttf", 22)
    m.eps.font = MakeFont("Oswald-Bold.ttf", 22)
end sub

sub onContent()
    c = m.top.itemContent
    if c = invalid then return
    m.title.text = c.title
    m.meta.text = c.ShortDescriptionLine1
    m.poster.uri = c.HDPosterUrl
    playable = IsTrue(c.playable)
    m.cant.visible = not playable
    m.cantLbl.visible = not playable
    if playable then m.poster.opacity = 1.0 else m.poster.opacity = 0.45
    n = ToInt(c.episodeCount)
    m.eps.visible = n > 1
    if n > 1 then m.eps.text = StrI(n).Trim() + " EPISODES"
    ' already on a SlamVision channel: a small "AIRS ON CH 12" tag, nothing else
    a = ToStr(c.airsOn)
    m.airs.visible = a <> ""
    m.airsBg.visible = a <> ""
    m.airs.text = "AIRS ON " + a
end sub

sub onFocus()
    on = m.top.focusPercent > 0.5 and m.top.gridHasFocus
    m.ring.visible = on
    if on then m.frame.color = "0x24345CFF" else m.frame.color = "0x121A2EFF"
end sub
