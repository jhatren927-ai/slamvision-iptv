' Search Archive.org & Watch (On Demand › SEARCH...). Watch only: nothing here adds or changes a channel.
'
' ui "search"   results grid      OK open · * new search · Back On Demand
' ui "sdetails" one title         seasons / episodes / Play · Back results
' ui "svod"     playing           Back details (video_url first, video_url_hq once on error)

sub SearchInit()
    m.s = { q: "", page: 1, more: false, loading: false, task: invalid, item: invalid, seasons: [], hq: "", triedHq: false, title: "", kb: invalid }
    m.sGroup = m.top.FindNode("search")
    m.sGrid = m.top.FindNode("sGrid")
    m.sTitle = m.top.FindNode("sTitle")
    m.sStatus = m.top.FindNode("sStatus")
    m.dGroup = m.top.FindNode("sDetails")
    m.dPoster = m.top.FindNode("dPoster")
    m.dTitle = m.top.FindNode("dTitle")
    m.dMeta = m.top.FindNode("dMeta")
    m.dSyn = m.top.FindNode("dSyn")
    m.dCant = m.top.FindNode("dCant")
    m.dSeasons = m.top.FindNode("dSeasons")
    m.dEps = m.top.FindNode("dEps")
    m.dHint = m.top.FindNode("dHint")
    m.sGrid.ObserveField("itemSelected", "onSearchSelect")
    m.sGrid.ObserveField("itemFocused", "onSearchFocus")
    m.dSeasons.ObserveField("itemFocused", "onSeasonFocus")
    m.dSeasons.ObserveField("itemSelected", "onSeasonSelect")
    m.dEps.ObserveField("itemSelected", "onEpisodeSelect")
    ob = "Oswald-Bold.ttf"
    orr = "Oswald-Regular.ttf"
    for each id in ["sLogo", "sTitle", "dTitle"]
        SetFont(id, ob, 44)
    end for
    SetFont("sSub", orr, 26)
    SetFont("sHint", orr, 24)
    SetFont("dHint", orr, 24)
    SetFont("sStatus", ob, 32)
    SetFont("dMeta", orr, 30)
    SetFont("dSyn", orr, 28)
    SetFont("dCant", ob, 34)
    m.dSeasons.font = MakeFont(ob, 30)
    m.dSeasons.focusedFont = MakeFont(ob, 30)
    m.dEps.font = MakeFont(orr, 28)
    m.dEps.focusedFont = MakeFont(ob, 28)
end sub

' ---------- keyboard ----------

sub OpenSearchKeyboard()
    kb = CreateObject("roSGNode", "StandardKeyboardDialog")
    if kb = invalid then kb = CreateObject("roSGNode", "KeyboardDialog")  ' older Roku OS
    kb.title = "Search Archive.org"
    kb.buttons = ["Search", "Cancel"]
    kb.text = m.s.q
    kb.ObserveField("buttonSelected", "onSearchKeyboard")
    m.s.kb = kb
    m.top.dialog = kb
end sub

sub onSearchKeyboard()
    kb = m.s.kb
    if kb = invalid then return
    pick = kb.buttonSelected
    text = ToStr(kb.text).Trim()
    kb.close = true
    m.s.kb = invalid
    if pick = 0 and text <> "" then RunSearch(text)
end sub

' ---------- results ----------

sub RunSearch(q as String)
    m.s.q = q
    m.s.page = 1
    m.s.more = false
    m.sGrid.content = CreateObject("roSGNode", "ContentNode")
    m.sTitle.text = "RESULTS FOR " + Chr(34) + UCase(q) + Chr(34)
    m.sStatus.text = "SEARCHING ARCHIVE.ORG" + Chr(8230)
    m.sStatus.visible = true
    ShowSearchScreen()
    SearchRequest({ kind: "search", q: q, page: 1 })
end sub

sub SearchRequest(req as Object)
    m.s.loading = true
    t = CreateObject("roSGNode", "SearchTask")
    t.request = req
    t.ObserveField("response", "onSearchResponse")
    m.s.task = t
    t.control = "RUN"
end sub

sub ShowSearchScreen()
    m.ui = "search"
    m.catalog.visible = false
    m.dGroup.visible = false
    m.sGroup.visible = true
    m.message.visible = false
    if m.sGrid.content <> invalid and m.sGrid.content.GetChildCount() > 0
        m.sGrid.SetFocus(true)
    else
        m.top.SetFocus(true)
    end if
end sub

sub onSearchResponse(event as Object)
    res = event.GetData()
    m.s.loading = false
    if not IsAA(res) then return
    if res.kind = "search"
        root = m.sGrid.content
        if root = invalid or ToInt(res.page) <> m.s.page then return
        if not IsTrue(res.ok)
            if root.GetChildCount() = 0
                m.sStatus.text = UCase(ToStr(res.error)) + "  " + Chr(183) + "  PRESS * TO SEARCH AGAIN"
                m.sStatus.visible = true
            end if
            return
        end if
        for each r in res.results
            AddSearchCard(root, r)
        end for
        m.s.more = IsTrue(res.more)
        n = root.GetChildCount()
        if n = 0
            m.sStatus.text = "NOTHING FOUND  " + Chr(183) + "  TRY A WRESTLER, PROMOTION OR SHOW NAME  " + Chr(183) + "  PRESS * TO SEARCH AGAIN"
            m.sStatus.visible = true
        else
            m.sStatus.visible = false
            if m.ui = "search" and not m.sGrid.HasFocus() then m.sGrid.SetFocus(true)
        end if
    else if res.kind = "item"
        if m.ui <> "sdetails" then return
        if not IsTrue(res.ok)
            m.dTitle.text = "COULDN'T OPEN THIS TITLE"
            m.dSyn.text = ToStr(res.error)
            return
        end if
        ShowDetails(res.item)
    end if
end sub

sub AddSearchCard(root as Object, r as Object)
    sep = "  " + Chr(183) + "  "
    c = root.CreateChild("ContentNode")
    c.id = ToStr(r.archive_id)
    c.title = ToStr(r.title)
    c.HDPosterUrl = ToStr(r.poster)
    c.SDPosterUrl = ToStr(r.poster)
    mins = ""
    d = ToInt(r.duration_sec)
    if d > 0 then mins = StrI(Int((d + 30) / 60)).Trim() + " MIN"
    yr = ""
    if r.year <> invalid then yr = ToStr(r.year)
    c.ShortDescriptionLine1 = JoinParts([yr, mins], sep)
    ' "CH 126 New Japan Pro-Wrestling" -> "CH 126"
    airs = ""
    parts = ToStr(r.airs_on).Split(" ")
    if parts.Count() >= 2 and parts[0] = "CH" then airs = "CH " + parts[1]
    c.AddFields({ playable: IsTrue(r.playable), episodeCount: ToInt(r.episode_count), airsOn: airs })
end sub

sub onSearchFocus()
    root = m.sGrid.content
    if root = invalid then return
    i = m.sGrid.itemFocused
    if m.s.more and not m.s.loading and i >= root.GetChildCount() - 10
        m.s.page = m.s.page + 1
        SearchRequest({ kind: "search", q: m.s.q, page: m.s.page })
    end if
end sub

sub onSearchSelect()
    root = m.sGrid.content
    if root = invalid then return
    c = root.GetChild(m.sGrid.itemSelected)
    if c = invalid then return
    m.ui = "sdetails"
    m.sGroup.visible = false
    m.dGroup.visible = true
    m.dPoster.uri = c.HDPosterUrl
    m.dTitle.text = c.title
    m.dMeta.text = c.ShortDescriptionLine1
    m.dSyn.text = "READING ARCHIVE.ORG" + Chr(8230)
    m.dCant.visible = false
    m.dSeasons.visible = false
    m.dEps.visible = false
    m.dHint.text = "BACK  RESULTS"
    m.top.SetFocus(true)
    m.s.item = invalid
    SearchRequest({ kind: "item", id: c.id })
end sub

' ---------- details ----------

sub ShowDetails(item as Object)
    sep = "  " + Chr(183) + "  "
    m.s.item = item
    m.dPoster.uri = ToStr(item.poster)
    m.dTitle.text = ToStr(item.title)
    yr = ""
    if item.year <> invalid then yr = ToStr(item.year)
    mins = ""
    d = ToInt(item.duration_sec)
    if d > 0 then mins = StrI(Int((d + 30) / 60)).Trim() + " MIN"
    eps = ""
    if ToInt(item.episode_count) > 1 then eps = StrI(ToInt(item.episode_count)).Trim() + " EPISODES"
    m.dMeta.text = JoinParts([yr, mins, eps], sep)
    m.dSyn.text = ToStr(item.synopsis)
    if not IsTrue(item.playable)
        m.dCant.text = "CAN'T PLAY HERE"
        m.dCant.visible = true
        m.dSeasons.visible = false
        m.dEps.visible = false
        m.dHint.text = "BACK  RESULTS"
        m.top.SetFocus(true)
        return
    end if
    m.dCant.visible = false
    m.s.seasons = GroupSeasons(item.episodes)
    if m.s.seasons.Count() = 0
        ' a single video
        list = CreateObject("roSGNode", "ContentNode")
        b = list.CreateChild("ContentNode")
        b.title = Chr(9654) + "  PLAY"
        m.dEps.content = list
        m.dEps.visible = true
        m.dSeasons.visible = false
        m.dHint.text = "OK  PLAY" + sep + "BACK  RESULTS"
        m.dEps.SetFocus(true)
        return
    end if
    sl = CreateObject("roSGNode", "ContentNode")
    for each s in m.s.seasons
        n = sl.CreateChild("ContentNode")
        n.title = s.label + "  (" + StrI(s.eps.Count()).Trim() + ")"
    end for
    m.dSeasons.content = sl
    m.dSeasons.visible = true
    m.dEps.visible = true
    FillEpisodes(0)
    m.dHint.text = "OK  PLAY / OPEN" + sep + "LEFT / RIGHT  SEASONS / EPISODES" + sep + "BACK  RESULTS"
    if m.s.seasons.Count() > 1 then m.dSeasons.SetFocus(true) else m.dEps.SetFocus(true)
end sub

' Episodes by season (season 0 = no season in the name), each season in episode order.
function GroupSeasons(list as Dynamic) as Object
    out = []
    if not IsArr(list) or list.Count() < 2 then return out
    bySeason = {}
    keys = []
    for each e in list
        s = 0
        if e.season <> invalid then s = ToInt(e.season)
        k = "s" + StrI(s).Trim()
        if bySeason[k] = invalid
            bySeason[k] = { season: s, eps: [] }
            keys.Push(k)
        end if
        bySeason[k].eps.Push(e)
    end for
    for each k in keys
        g = bySeason[k]
        ' the site already sends episodes in natural order (S01E01, S01E02 ...)
        if g.season > 0 then g.label = "SEASON " + StrI(g.season).Trim() else g.label = "EPISODES"
        out.Push(g)
    end for
    ' numbered seasons first, in order; unnumbered last
    sorted = []
    for s = 1 to 99
        for each g in out
            if g.season = s then sorted.Push(g)
        end for
    end for
    for each g in out
        if g.season = 0 then sorted.Push(g)
    end for
    return sorted
end function

sub FillEpisodes(si as Integer)
    if si < 0 or si >= m.s.seasons.Count() then return
    list = CreateObject("roSGNode", "ContentNode")
    i = 1
    for each e in m.s.seasons[si].eps
        n = list.CreateChild("ContentNode")
        num = StrI(i).Trim()
        if e.episode <> invalid then num = "E" + StrI(ToInt(e.episode)).Trim()
        mins = ""
        d = ToInt(e.duration_sec)
        if d > 0 then mins = "   " + StrI(Int((d + 30) / 60)).Trim() + " MIN"
        n.title = num + "   " + ToStr(e.title) + mins
        i = i + 1
    end for
    m.dEps.content = list
    m.dEps.jumpToItem = 0
end sub

sub onSeasonFocus()
    if m.ui = "sdetails" then FillEpisodes(m.dSeasons.itemFocused)
end sub

sub onSeasonSelect()
    FillEpisodes(m.dSeasons.itemSelected)
    m.dEps.SetFocus(true)
end sub

sub onEpisodeSelect()
    item = m.s.item
    if item = invalid then return
    if m.s.seasons.Count() = 0
        PlayArchive(ToStr(item.video_url), ToStr(item.video_url_hq), ToStr(item.title))
        return
    end if
    si = m.dSeasons.itemFocused
    if si < 0 or si >= m.s.seasons.Count() then si = 0
    eps = m.s.seasons[si].eps
    ei = m.dEps.itemSelected
    if ei < 0 or ei >= eps.Count() then return
    e = eps[ei]
    PlayArchive(ToStr(e.video_url), ToStr(e.video_url_hq), ToStr(item.title) + "  " + Chr(183) + "  " + ToStr(e.title))
end sub

' ---------- playing ----------

sub PlayArchive(url as String, hq as String, title as String)
    if url = ""
        ShowMessage("CAN'T PLAY HERE", "Archive.org has no playable copy of this one.", 4)
        return
    end if
    m.s.hq = hq
    m.s.triedHq = false
    m.s.title = title
    m.ui = "svod"
    m.playMode = "svod"
    m.dGroup.visible = false
    m.sGroup.visible = false
    m.catalog.visible = false
    m.banner.visible = false
    ShowStatic(false, "")
    SetVideoRect(false)
    StartArchiveVideo(url)
    SignalLaunched()
end sub

sub StartArchiveVideo(url as String)
    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.streamFormat = "mp4"
    c.title = m.s.title
    DLog("PLAY archive '" + m.s.title + "' " + url)
    m.video.content = c
    m.video.enableUI = true
    m.video.control = "play"
    m.video.SetFocus(true)
end sub

' The TV-friendly copy failed: try the sharp copy once, then give up gracefully.
sub ArchivePlaybackError(errMsg as Dynamic)
    DLog("archive playback error: " + ToStr(errMsg))
    if not m.s.triedHq and m.s.hq <> ""
        m.s.triedHq = true
        StartArchiveVideo(m.s.hq)
        return
    end if
    CloseArchiveVideo()
    ShowMessage("CAN'T PLAY HERE", "This video won't play on Roku. Try another one.", 4)
end sub

sub CloseArchiveVideo()
    m.video.control = "stop"
    m.video.enableUI = false
    m.playMode = "none"
    m.ui = "sdetails"
    m.dGroup.visible = true
    if m.dEps.visible then m.dEps.SetFocus(true) else m.top.SetFocus(true)
end sub

' ---------- keys ----------

function SearchKey(k as String) as Boolean
    if m.ui = "svod"
        if k = "back"
            CloseArchiveVideo()
            return true
        end if
        if k = "replay"
            InstantReplay()
            return true
        end if
        return false
    end if
    if m.ui = "sdetails"
        if k = "back"
            if m.sGrid.content <> invalid and m.sGrid.content.GetChildCount() > 0
                ShowSearchScreen()
            else
                CloseSearch()
            end if
            return true
        end if
        if k = "left" and m.dSeasons.visible
            m.dSeasons.SetFocus(true)
            return true
        end if
        if k = "right" and m.dEps.visible
            m.dEps.SetFocus(true)
            return true
        end if
        if k = "options"
            OpenSearchKeyboard()
            return true
        end if
        return true
    end if
    ' results
    if k = "back"
        CloseSearch()
        return true
    end if
    if k = "options"
        OpenSearchKeyboard()
        return true
    end if
    return true
end function

sub CloseSearch()
    m.sGroup.visible = false
    m.dGroup.visible = false
    OpenCatalog()
end sub
