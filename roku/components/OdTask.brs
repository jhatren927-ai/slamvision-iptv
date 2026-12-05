' On Demand loader thread.
'
' Requests (m.top.request):
'   { kind: "index" }
'   { kind: "shelf", id, offset, limit }   -> a page of item ContentNodes
'   { kind: "find", id }                   -> one item, for deep links
' Every answer is a ContentNode on m.top.page with fields
'   reqKind, shelfId, offset, total, ok, error  (+ children = items or rows)
'
' Parsed shelves are kept in a small LRU (m.cacheMax) so paging through a big
' shelf doesn't re-download it, but memory stays bounded.

sub init()
    m.top.functionName = "OdRun"
end sub

sub OdRun()
    port = CreateObject("roMessagePort")
    m.top.ObserveField("request", port)
    m.cache = {}
    m.cacheOrder = []
    m.cacheMax = 3
    DLog("od task up")
    ' A request written before this thread started observing would be missed.
    first = m.top.request
    if IsAA(first) and ToStr(first.kind) <> "" then OdSafeHandle(first)
    while true
        msg = Wait(0, port)
        batch = []
        while msg <> invalid
            if Type(msg) = "roSGNodeEvent" and msg.GetField() = "request"
                req = msg.GetData()
                if IsAA(req) then batch.Push(req)
            end if
            msg = port.GetMessage()
        end while
        ' The render thread sends the focused row first, then its neighbours.
        for each req in batch
            OdSafeHandle(req)
        end for
    end while
end sub

sub OdSafeHandle(req as Object)
    DLog("od " + ToStr(req.kind) + " " + ToStr(req.id) + " @" + StrI(ToInt(req.offset)).Trim())
    try
        OdHandle(req)
    catch e
        DLog("od error: " + FormatErr(e))
        OdSend(OdPage(req, false, FormatErr(e)))
    end try
end sub

sub OdHandle(req as Object)
    kind = ToStr(req.kind)
    if kind = "index"
        res = OdFetch(OdIndexUrls())
        if not res.ok
            OdSend(OdPage(req, false, res.error))
            return
        end if
        idx = OdParseIndex(res.body)
        if not idx.ok
            OdSend(OdPage(req, false, idx.error))
            return
        end if
        page = OdPage(req, true, "")
        page.AddFields({ sections: idx.sections })
        page.total = idx.total
        for each s in idx.shelves
            row = page.CreateChild("ContentNode")
            row.AddFields({ shelfId: s.id, section: s.section, shelfTitle: s.title, count: s.count, state: "idle", loaded: 0 })
            row.title = UCase(s.title) + "   " + Chr(183) + "   " + StrI(s.count).Trim() + " TAPES"
            OdAddLoader(row, "loading")
        end for
        OdSend(page)
    else if kind = "shelf"
        sid = ToStr(req.id)
        shelf = OdShelf(sid)
        if not shelf.ok
            OdSend(OdPage(req, false, shelf.error))
            return
        end if
        items = shelf.items
        page = OdPage(req, true, "")
        page.total = items.Count()
        first = ToInt(req.offset)
        last = first + ToInt(req.limit) - 1
        if last > items.Count() - 1 then last = items.Count() - 1
        for i = first to last
            OdAddItem(page, items[i])
        end for
        OdSend(page)
    else if kind = "find"
        want = ToStr(req.id)
        sid = OdShelfForId(want)
        found = invalid
        if sid <> ""
            shelf = OdShelf(sid)
            if shelf.ok
                for each e in shelf.items
                    if ToStr(e.id) = want
                        found = e
                        exit for
                    end if
                end for
            end if
        end if
        if found = invalid
            OdSend(OdPage(req, false, "That tape isn't in the On Demand library"))
        else
            page = OdPage(req, true, "")
            page.total = 1
            OdAddItem(page, found)
            OdSend(page)
        end if
    else
        OdSend(OdPage(req, false, "Unknown request"))
    end if
end sub

function OdPage(req as Object, ok as Boolean, err as String) as Object
    page = CreateObject("roSGNode", "ContentNode")
    page.AddFields({ reqKind: ToStr(req.kind), shelfId: ToStr(req.id), offset: ToInt(req.offset), total: 0, ok: ok, error: err, token: ToInt(req.token) })
    return page
end function

sub OdSend(page as Object)
    m.top.page = page
end sub

sub OdAddItem(parent as Object, e as Object)
    f = OdItemFields(e)
    c = parent.CreateChild("ContentNode")
    c.id = f.id
    c.title = f.title
    c.url = f.url
    c.HDPosterUrl = f.logo
    c.SDPosterUrl = f.logo
    c.length = f.duration
    c.ShortDescriptionLine1 = f.cardMeta
    c.ShortDescriptionLine2 = f.detailMeta
end sub

' Loader / error card. Its id starts with "__" so the UI can tell it apart.
sub OdAddLoader(parent as Object, kind as String)
    c = parent.CreateChild("ContentNode")
    c.id = "__" + kind
    c.title = "LOADING" + Chr(8230)
    c.ShortDescriptionLine1 = ""
end sub

' Parsed shelf, from the LRU cache or the network.
function OdShelf(sid as String) as Object
    hit = m.cache[sid]
    if hit <> invalid
        OdTouch(sid)
        return hit
    end if
    res = OdFetch(OdShelfUrls(sid))
    if not res.ok then return { ok: false, error: res.error }
    shelf = OdParseShelf(res.body)
    if not shelf.ok then return shelf
    m.cache[sid] = shelf
    OdTouch(sid)
    while m.cacheOrder.Count() > m.cacheMax
        old = m.cacheOrder.Shift()
        m.cache.Delete(old)
    end while
    return shelf
end function

sub OdTouch(sid as String)
    keep = []
    for each k in m.cacheOrder
        if k <> sid then keep.Push(k)
    end for
    keep.Push(sid)
    m.cacheOrder = keep
end sub

' Try each URL in turn (durable path first).
function OdFetch(urls as Object) as Object
    lastErr = "Network error"
    for each u in urls
        res = HttpGet(u)
        if res.ok then return res
        lastErr = res.error
    end for
    return { ok: false, error: lastErr }
end function
