' Search Archive.org & Watch: one request per run (the render thread starts a new task each time).

sub init()
    m.top.functionName = "SearchRun"
end sub

sub SearchRun()
    req = m.top.request
    kind = ""
    if IsAA(req) then kind = ToStr(req.kind)
    try
        if kind = "search"
            url = ApiBase() + "/api/archive/search?wrestling=1&page=" + StrI(ToInt(req.page)).Trim() + "&q=" + UriEscape(ToStr(req.q))
            res = HttpGetOnce(url)
            if not res.ok
                m.top.response = { ok: false, kind: kind, error: res.error, page: ToInt(req.page) }
                return
            end if
            data = ParseJson(res.body)
            if not IsAA(data) or not IsArr(data.results)
                m.top.response = { ok: false, kind: kind, error: "Bad answer from SlamVision", page: ToInt(req.page) }
                return
            end if
            m.top.response = { ok: true, kind: kind, error: "", results: data.results, page: ToInt(data.page), more: IsTrue(data.more) }
        else if kind = "item"
            res = HttpGetOnce(ApiBase() + "/api/archive/item/" + UriEscape(ToStr(req.id)))
            if not res.ok
                m.top.response = { ok: false, kind: kind, error: res.error }
                return
            end if
            data = ParseJson(res.body)
            if not IsAA(data) or ToStr(data.archive_id) = ""
                m.top.response = { ok: false, kind: kind, error: "Bad answer from SlamVision" }
                return
            end if
            m.top.response = { ok: true, kind: kind, error: "", item: data }
        else if kind = "shortcuts" or kind = "version"
            ' starter searches, or the "new version available" file (Roku block)
            url = ApiBase() + "/api/archive/shortcuts"
            if kind = "version" then url = ApiBase() + "/slamvision-version.json"
            res = HttpGetOnce(url)
            data = invalid
            if res.ok then data = ParseJson(res.body)
            if not IsAA(data)
                m.top.response = { ok: false, kind: kind, error: "no answer" }
                return
            end if
            m.top.response = { ok: true, kind: kind, error: "", data: data }
        else
            m.top.response = { ok: false, kind: kind, error: "Unknown request" }
        end if
    catch e
        m.top.response = { ok: false, kind: kind, error: FormatErr(e) }
    end try
end sub

' One try with a 25 s wait: the site already waits up to 20 s on Archive.org, and a
' friendly "isn't answering" beats three slow retries. Errors keep the site's message.
function HttpGetOnce(url as String) as Object
    xfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    xfer.SetUrl(url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.AddHeader("User-Agent", "Mozilla/5.0 (compatible; SlamVision-Roku/1.5.0)")
    xfer.AddHeader("Accept", "application/json")
    xfer.RetainBodyOnError(true)
    xfer.EnableEncodings(true)
    if not xfer.AsyncGetToString() then return { ok: false, error: "Couldn't reach SlamVision" }
    msg = Wait(25000, port)
    if Type(msg) <> "roUrlEvent"
        xfer.AsyncCancel()
        return { ok: false, error: "Archive.org isn't answering, try again" }
    end if
    code = msg.GetResponseCode()
    if code = 200 then return { ok: true, body: msg.GetString() }
    detail = ""
    body = ParseJson(msg.GetString())
    if IsAA(body) and body.detail <> invalid then detail = ToStr(body.detail)
    if detail = ""
        if code = 429
            detail = "Too many searches, wait a minute and try again"
        else if code = 502 or code = 504 or code < 0
            detail = "Archive.org isn't answering, try again"
        else
            detail = "Search failed (HTTP " + StrI(code).Trim() + ")"
        end if
    end if
    return { ok: false, error: detail }
end function
