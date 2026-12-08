' Entry point. Roku OS calls Main() when the app opens.
sub Main()
    print "[HomeCinema] Starting"

    port = CreateObject("roMessagePort")
    screen = CreateObject("roSGScreen")
    screen.SetMessagePort(port)
    screen.CreateScene("HomeScene")
    screen.Show()

    while true
        msg = wait(0, port)
        if type(msg) = "roSGScreenEvent" and msg.isScreenClosed()
            print "[HomeCinema] Closed"
            return
        end if
    end while
end sub
