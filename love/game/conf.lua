function love.conf(t)
  t.identity = "szczurolap"
  t.version = "11.5"
  t.window.title = "Szczurołap – paczka testowa"
  t.window.width, t.window.height = 640, 480
  t.window.resizable = true
  -- na konsoli skrypt startowy ustawia pelny ekran
  t.window.fullscreen = os.getenv("SZCZUROLAP_FULLSCREEN") == "1"
  t.window.fullscreentype = "desktop"
  t.modules.physics, t.modules.video, t.modules.touch = false, false, false
end
