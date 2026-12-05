' Shared HTTP GET with retries, used by ApiTask and OdTask (task threads only).

function HttpGet(url as String) as Object
    lastErr = "Network error"
    for attempt = 1 to 3
        xfer = CreateObject("roUrlTransfer")
        port = CreateObject("roMessagePort")
        xfer.SetMessagePort(port)
        xfer.SetUrl(url)
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        xfer.AddHeader("User-Agent", "Mozilla/5.0 (compatible; SlamVision-Roku/1.3.0)")
        xfer.AddHeader("Accept", "*/*")
        xfer.RetainBodyOnError(true)
        xfer.EnableEncodings(true)
        if xfer.AsyncGetToString()
            msg = Wait(25000, port)
            if Type(msg) = "roUrlEvent"
                code = msg.GetResponseCode()
                if code = 200
                    return { ok: true, body: msg.GetString() }
                end if
                lastErr = "HTTP " + StrI(code).Trim()
            else
                xfer.AsyncCancel()
                lastErr = "Timed out"
            end if
        end if
        Sleep(800 * attempt)
    end for
    return { ok: false, error: lastErr }
end function
