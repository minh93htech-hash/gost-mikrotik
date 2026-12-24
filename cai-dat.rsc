# cai-dat.rsc - CAI TAT CA CHI TREN ROUTER: proxy GOST + trang quan ly tieng Viet (gost-panel)
# Cai: dan vao Terminal cua router:
#   /tool fetch url=https://raw.githubusercontent.com/minh93htech-hash/gost-mikrotik/main/cai-dat.rsc
#   /import cai-dat.rsc
# Script tu tai gost-panel dung loai chip tu $nguon. Muon cai khong tai tu GitHub: keo them gost-panel-<chip>
# (amd64 / arm64 / armv7) vao Files truoc khi /import - co file san thi script khong tai.
# (Dung raw.githubusercontent.com; link Releases lam /tool fetch loi "too big field size".)
# Khong can may Windows, khong can sua file. Script tu:
#   - dem cac phien PPPoE ten pppoe-out1, pppoe-out2, ... -> moi phien mot proxy (HTTP + SOCKS5, cong 45678)
#   - nhan biet loai chip, lay dung ban gost-panel (file da keo vao Files, neu khong co thi tai tu $nguon)
#   - dung mang, tuong lua, 2 container; gost-panel tu sinh cau hinh GOST voi mat khau ngau nhien
# Xong: tu may trong LAN mo http://172.30.1.2:8080 (lan dau hoi dat mat khau trang), bam "Xuat danh sach" de lay proxy.
#
# Lan dau tren router chua bat container: script bat device-mode -> BAM NUT tren router trong 5 phut
# (router khoi dong lai) -> chay lai dung lenh /import nay.
# Muon cai lai: /import 99-go-bo.rsc truoc. Cai lai GIU NGUYEN tai khoan khach (dung lai gost-cfg/gost.yaml);
# muon tao moi hoan toan thi xoa file gost-cfg/gost.yaml truoc.
# Moi doi tuong tao ra co comment "gost-proj" (go bo bang 99-go-bo.rsc). Da chay thu RouterOS 7.23.1 x86.
{
  # ===== Tuy chon (thuong de nguyen) =====
  :local soProxy 0                ;# 0 = tu dem pppoe-out1..N
  :local mbps 50                  ;# toc do toi da moi proxy (0 = khong gioi han); doi sau tren trang quan ly
  :local port 45678
  :local pppoePrefix "pppoe-out"
  # dia chi tai gost-panel-amd64/-arm64/-armv7; de trong "" = khong tai, phai keo file vao Files
  :local nguon "https://raw.githubusercontent.com/minh93htech-hash/gost-mikrotik/main/dist"
  :local imageGost "gogost/gost:3.3.3"
  :local imagePanel "alpine:3.20"

  :local nhan "gost-proj"
  :local net "172.30.0."
  :local pnet "172.30.1."
  :local hostStart 10
  :local apiHost 2

  # ---------- 0. Dieu kien ----------
  :if ([:len [/system/package find where name="container"]] = 0) do={
    :error "CHUA CAI GOI container: tai goi container dung phien ban RouterOS (mikrotik.com/download), keo vao Files roi khoi dong lai router."
  }
  :local dm [/system/device-mode/get container]
  :if (!(($dm = true) or ($dm = "yes") or ($dm = "true"))) do={
    :put "Dang bat container (device-mode). BAM NUT BAT KY tren router trong 5 phut; router se khoi dong lai."
    :put "Sau khi router len lai: chay lai lenh /import cai-dat.rsc"
    /system/device-mode/update container=yes
    :error "Cho bam nut xac nhan."
  }
  :if ([:len [/interface/veth find where name="veth-gost"]] > 0) do={
    :error "Da cai roi (co veth-gost). Muon cai lai: /import 99-go-bo.rsc truoc."
  }
  :if ([:len [/container find where comment~"^gost-proj"]] > 0) do={
    :error "Con container gost-proj tu lan cai truoc: /import 99-go-bo.rsc truoc."
  }

  # Dong ho sai -> chung chi Docker Hub bi coi la chua / het hieu luc -> container bao "auth error" (gap that 24/12/2026).
  # Kiem tra truoc khi tao bat cu thu gi. Loi khac (vd router thieu CA) thi bo qua, khong chan cai.
  :onerror e in={
    /tool fetch url="https://auth.docker.io/token\?service=registry.docker.io" check-certificate=yes output=none
  } do={
    :if ([:typeof [:find $e "cert not valid"]] != "nil") do={
      :error ("DONG HO ROUTER SAI (" . [/system clock get date] . " " . [/system clock get time] . "). Chay: /system ntp client set enabled=yes servers=time.cloudflare.com,pool.ntp.org  - cho 30 giay roi chay lai /import cai-dat.rsc")
    }
  }

  # So proxy = so lon nhat trong ten pppoe-outX
  :if ($soProxy = 0) do={
    :foreach i in=[/interface find where name~("^" . $pppoePrefix . "[0-9]+\$")] do={
      :local nm [/interface get $i name]
      :local k [:tonum [:pick $nm [:len $pppoePrefix] [:len $nm]]]
      :if ($k > $soProxy) do={ :set soProxy $k }
    }
  }
  :if ($soProxy < 1) do={
    :error ("Khong thay phien PPPoE nao ten " . $pppoePrefix . "1, " . $pppoePrefix . "2... Quay PPPoE truoc (hoac sua bien pppoePrefix).")
  }
  :if ($soProxy > 200) do={ :error "Toi da 200 proxy." }

  # Loai chip -> ban gost-panel
  :local arch [/system/resource get architecture-name]
  :local ban ""
  :if ($arch = "x86_64") do={ :set ban "amd64" }
  :if ($arch = "arm64") do={ :set ban "arm64" }
  :if ($arch = "arm") do={ :set ban "armv7" }
  :if ($ban = "") do={ :error ("Chip " . $arch . " khong chay duoc container GOST (can ARM, ARM64 hoac x86).") }

  :if ([:len [/file find where name="gpanel-cfg"]] = 0) do={ /file add name=gpanel-cfg type=directory }
  :if ([:len [/file find where name="gost-cfg"]] = 0) do={ /file add name=gost-cfg type=directory }
  :local bin ("gpanel-cfg/gost-panel-" . $ban)
  # File panel keo vao ngoai cung Files (khong vao thu muc) -> tu chuyen vao gpanel-cfg
  :if (([:len [/file find where name=$bin]] = 0) and ([:len [/file find where name=("gost-panel-" . $ban)]] > 0)) do={
    /file set ("gost-panel-" . $ban) name=$bin
    :delay 1s
  }
  :if (([:len [/file find where name=$bin]] = 0) and ([:len $nguon] > 0)) do={
    :put ("Dang tai gost-panel-" . $ban . " ...")
    /tool fetch url=($nguon . "/gost-panel-" . $ban) dst-path=$bin
    :delay 2s
  }
  :if ([:len [/file find where name=$bin]] = 0) do={
    :error ("Thieu file " . $bin . ": keo file gost-panel-" . $ban . " vao Files cua router (ngoai cung hoac trong gpanel-cfg) roi chay lai.")
  }
  :if ([/file get $bin size] < 1000000) do={ :error ("File " . $bin . " qua nho (tai loi?): xoa di roi chay lai.") }

  :local giuYaml ([:len [/file find where name="gost-cfg/gost.yaml"]] > 0)
  :local pppoeCo 0
  :local nums ({})
  :for i from=1 to=$soProxy do={ :if ([:len [/interface find where name=($pppoePrefix . $i)]] > 0) do={ :set pppoeCo ($pppoeCo + 1); :set nums ($nums, $i) } }
  # Giu cho san 20 IP du tru tren veth-gost: them proxy sau (trang quan ly) khong phai khoi dong lai GOST
  :local duTru ($soProxy + 20)
  :if (($hostStart + $duTru) > 254) do={ :set duTru (254 - $hostStart) }
  :put ("Chip " . $arch . ", " . $soProxy . " proxy (" . $pppoeCo . " phien PPPoE co san), " . $mbps . " Mbps, cong " . $port)

  # ---------- 1. File cau hinh panel ----------
  :local ghi do={
    :if ([:len [/file find where name=$f]] > 0) do={ /file set $f contents=$c } else={ /file add name=$f contents=$c }
  }
  $ghi f="gpanel-cfg/run.sh" c=("#!/bin/sh\n# sinh boi cai-dat.rsc: file keo vao router khong co quyen chay -> chep ra va chmod\ncp /etc/gpanel/gost-panel-" . $ban . " /usr/local/bin/gost-panel && chmod 755 /usr/local/bin/gost-panel || exit 1\nexec /usr/local/bin/gost-panel -c /etc/gpanel/panel.json\n")

  # KHONG ghi mat khau vao file: RouterOS ghi nguyen noi dung "/file add|set contents=" vao /log.
  # cai-dat.json chi co tham so; panel tu sinh mat khau (xem panel/init.go), giu mat khau trang neu cai lai.
  :local ini ({})
  :set ($ini->"proxy_count") $soProxy
  :set ($ini->"proxy_nums") $nums
  :set ($ini->"limit_mbps") $mbps
  :set ($ini->"net") $net
  :set ($ini->"host_start") $hostStart
  :set ($ini->"api_host") $apiHost
  :set ($ini->"api_port") 18080
  :set ($ini->"user_prefix") "khach"
  :local pc ({})
  :set ($pc->"listen") ":8080"
  :set ($pc->"gost_yaml") "/etc/gost/gost.yaml"
  :set ($pc->"ros_addr") ($pnet . "1:8728")
  :set ($pc->"ros_user") "gost-panel"
  :set ($pc->"pppoe_prefix") $pppoePrefix
  :set ($pc->"proxy_port") $port
  :set ($pc->"state_file") "/etc/gpanel/state.json"
  :set ($pc->"init") $ini
  :if ([:len [/file find where name="gpanel-cfg/ros-pass.txt"]] > 0) do={ /file remove "gpanel-cfg/ros-pass.txt" }
  $ghi f="gpanel-cfg/cai-dat.json" c=[:serialize to=json $pc]

  # ---------- 2. Mang cho proxy (giong 02-mang-gost.rsc) ----------
  :if ([:len [/interface/list find where name="PROXY-WAN"]] = 0) do={ /interface/list add name=PROXY-WAN comment=$nhan }
  :local addrs ($net . $apiHost . "/24")
  :for i from=1 to=$duTru do={ :set addrs ($addrs . "," . $net . ($hostStart + $i) . "/24") }
  /interface/veth add name=veth-gost address=$addrs gateway=($net . "1") comment=$nhan
  /ip/address add address=($net . "1/24") interface=veth-gost comment=$nhan
  # Tra loi ve LAN / container di bang main - dat TRUOC rule theo IP nguon (thieu thi may LAN dung proxy
  # hay vao Web API bi tra loi qua PPPoE). LAN = moi mang gan TINH tren router (bo dia chi dong: PPPoE, DHCP WAN).
  # Khong dung ca dai 10/8, 192.168/16: khach co IP rieng (vd cung nha mang) se bi tra loi sai duong.
  :local lans ({($net . "0/24"); ($pnet . "0/24")})
  :foreach a in=[/ip/address find where dynamic=no disabled=no] do={
    :local ifn [/ip/address get $a interface]
    :local ad [/ip/address get $a address]
    :local nw ([/ip/address get $a network] . "/" . [:pick $ad ([:find $ad "/"] + 1) [:len $ad]])
    :if (([:find $ifn $pppoePrefix] != 0) and ([:typeof [:find $lans $nw]] = "nil")) do={ :set lans ($lans, $nw) }
  }
  :foreach d in=$lans do={
    /routing/rule add dst-address=$d action=lookup table=main comment=$nhan
  }
  :put ("Mang noi bo di bang main: " . [:tostr $lans])
  :for i from=1 to=$soProxy do={
    :local ifn ($pppoePrefix . $i)
    :local ip ($net . ($hostStart + $i))
    :local tbl ("rt-gost" . $i)
    :if ([:len [/interface find where name=$ifn]] > 0) do={
      /interface/list/member add list=PROXY-WAN interface=$ifn comment=$nhan
      :if ([:len [/routing/table find where name=$tbl]] = 0) do={ /routing/table add name=$tbl fib comment=$nhan }
      /ip/route add gateway=$ifn routing-table=$tbl comment=$nhan
      /routing/rule add src-address=($ip . "/32") action=lookup-only-in-table table=$tbl comment=$nhan
      /ip/firewall/nat add chain=dstnat in-interface=$ifn protocol=tcp dst-port=$port action=dst-nat to-addresses=$ip comment=$nhan
    }
  }
  /ip/firewall/nat add chain=srcnat out-interface-list=PROXY-WAN action=masquerade comment=$nhan

  # ---------- 3. Mang + tai khoan RouterOS cho panel (giong 04-panel.rsc) ----------
  /interface/veth add name=veth-gpanel address=($pnet . "2/24") gateway=($pnet . "1") comment=$nhan
  /ip/address add address=($pnet . "1/24") interface=veth-gpanel comment=$nhan
  # test: panel ping 8.8.8.8 qua tung phien khi kiem tra proxy
  :if ([:len [/user/group find where name="gost-panel"]] = 0) do={ /user/group add name=gost-panel policy=api,read,write,test comment=$nhan }
  /user/group set [find where name="gost-panel"] policy=api,read,write,test
  :if ([:len [/user find where name="gost-panel"]] > 0) do={ /user remove [find where name="gost-panel"] }
  :local svc [:pick [/ip/service find where name="api" and dynamic=no] 0]
  :if ([/ip/service get $svc disabled]) do={
    :put "CANH BAO: dich vu api (8728) dang tat - nut Doi IP tren trang se khong chay. Bat: /ip/service enable api"
  } else={
    # RouterOS 7.24 doi ten "address" thanh "available-from" (get ... address tra ve rong) -> doc ca hai
    :local sm [/ip/service get $svc]
    :local a ($sm->"available-from")
    :if ([:len $a] = 0) do={ :set a ($sm->"address") }
    :if ([:len $a] > 0) do={
      :local has false
      :foreach x in=$a do={ :if (($x = ($pnet . "2/32")) or ($x = ($pnet . "0/24"))) do={ :set has true } }
      :if (!$has) do={ /ip/service set $svc address=($a, ($pnet . "2/32")) }
    }
  }

  # ---------- 4. Tuong lua (dua len dau danh sach) ----------
  :foreach d in={"10.0.0.0/8";"172.16.0.0/12";"192.168.0.0/16";"100.64.0.0/10";"169.254.0.0/16"} do={
    /ip/firewall/address-list add list=GOST-NOI-BO address=$d comment=$nhan
  }
  :local old [/ip/firewall/filter find where dynamic=no]
  :local new ({})
  # panel goi RouterOS API; ngoai ra 2 container khong mo ket noi moi vao router
  :set new ($new, [/ip/firewall/filter add chain=input in-interface=veth-gpanel src-address=($pnet . "2") protocol=tcp dst-port=8728 action=accept comment=$nhan])
  :set new ($new, [/ip/firewall/filter add chain=input in-interface=veth-gpanel connection-state=new action=drop comment=$nhan])
  :set new ($new, [/ip/firewall/filter add chain=input in-interface=veth-gost connection-state=new action=drop comment=$nhan])
  # tu internet (phien PPPoE) khong vao Web API va trang quan ly
  :set new ($new, [/ip/firewall/filter add chain=forward in-interface-list=PROXY-WAN dst-address=($net . $apiHost) connection-state=new action=drop comment=$nhan])
  :set new ($new, [/ip/firewall/filter add chain=forward in-interface-list=PROXY-WAN dst-address=($pnet . "0/24") connection-state=new action=drop comment=$nhan])
  # khach mua proxy khong duoc vao LAN, router, mang noi bo nha mang
  :set new ($new, [/ip/firewall/filter add chain=forward src-address=($net . "0/24") dst-address-list=GOST-NOI-BO connection-state=new action=drop comment=$nhan])
  # panel dang o che do khong mat khau (cai lai giu panel.json, gost.yaml): dung rule chan IP la TRUOC khi GOST chay
  :if ([:len [/file find where name="gpanel-cfg/panel.json"]] > 0) do={
    :local mo false
    :onerror e in={
      :local pj [:deserialize from=json value=[/file get "gpanel-cfg/panel.json" contents]]
      :if (($pj->"open") = true) do={ :set mo true }
    } do={ :set mo true }
    :if ($mo) do={
      :foreach d in={"10.0.0.0/8";"172.16.0.0/12";"192.168.0.0/16"} do={ /ip/firewall/address-list add list=GOST-CHO-PHEP address=$d comment=$nhan }
      :set new ($new, [/ip/firewall/filter add chain=forward dst-address=($net . "0/24") src-address-list=!GOST-CHO-PHEP connection-state=new action=drop comment=$nhan])
    }
  }
  :if ([:len $old] > 0) do={
    :foreach r in=$new do={ /ip/firewall/filter move $r destination=[:pick $old 0] }
  }

  # ---------- 5. Container ----------
  :if ([/container/config get registry-url] = "") do={ /container/config set registry-url=https://registry-1.docker.io }
  :if ([/container/config get tmpdir] = "") do={ /container/config set tmpdir=gost-tmp }
  :foreach d in={"gost-root";"gpanel-root"} do={
    :if (([:len [/file find where name=$d]] > 0) and ([:len [/container find where root-dir~$d]] = 0)) do={
      /file remove [find where name=$d]
      :delay 2s
    }
  }
  :if ([:len [/container/mounts find where list="MOUNT_GOST"]] = 0) do={
    /container/mounts add list=MOUNT_GOST src=/gost-cfg dst=/etc/gost comment=$nhan
  }
  :if ([:len [/container/mounts find where list="MOUNT_GPANEL"]] = 0) do={
    /container/mounts add list=MOUNT_GPANEL src=/gpanel-cfg dst=/etc/gpanel comment=$nhan
    /container/mounts add list=MOUNT_GPANEL src=/gost-cfg dst=/etc/gost comment=$nhan
  }

  # 5a. panel truoc: no sinh gost.yaml
  :put "Dang tai image panel (alpine ~4 MB)..."
  /container add remote-image=$imagePanel interface=veth-gpanel root-dir=gpanel-root mountlists=MOUNT_GPANEL \
      entrypoint="/bin/sh" cmd="/etc/gpanel/run.sh" start-on-boot=yes logging=yes memory-high=64M comment=($nhan . "-panel")
  :local cp [/container find where comment=($nhan . "-panel")]
  :local t 0
  :while (([/container get $cp stopped] != true) and ($t < 180)) do={ :delay 1s; :set t ($t + 1) }
  :if ([/container get $cp stopped] != true) do={
    :error "Tai image panel qua 3 phut chua xong: kiem tra router ra internet, DNS, dong ho (NTP). Xem /container print va /log print."
  }
  /container start $cp
  # panel sinh mat khau tai khoan RouterOS vao ros-pass.txt -> tao user (mat khau khong ghi vao log) -> xoa file
  :set t 0
  :while (([:len [/file find where name="gpanel-cfg/ros-pass.txt"]] = 0) and ($t < 60)) do={ :delay 1s; :set t ($t + 1) }
  :if ([:len [/file find where name="gpanel-cfg/ros-pass.txt"]] = 0) do={
    :error "Panel khong chay duoc (chua co ros-pass.txt sau 60 giay): xem /log print where topics~\"container\""
  }
  :delay 1s
  :local rp [/file get "gpanel-cfg/ros-pass.txt" contents]
  :if ([:len $rp] < 16) do={ :error "ros-pass.txt loi" }
  /user add name=gost-panel group=gost-panel password=$rp address=($pnet . "2/32") comment=$nhan
  /file remove "gpanel-cfg/ros-pass.txt"
  :set t 0
  :while (([:len [/file find where name="gost-cfg/gost.yaml"]] = 0) and ($t < 60)) do={ :delay 1s; :set t ($t + 1) }
  :if ([:len [/file find where name="gost-cfg/gost.yaml"]] = 0) do={
    :error "Panel chua sinh duoc gost-cfg/gost.yaml sau 60 giay: xem /log print where topics~\"container\""
  }
  :if ($giuYaml) do={ :put "Dung lai gost-cfg/gost.yaml cu (giu tai khoan khach)." } else={ :put "Panel da sinh gost-cfg/gost.yaml (mat khau ngau nhien)." }

  # 5b. GOST
  :put ("Dang tai image " . $imageGost . " (~22 MB)...")
  /container add remote-image=$imageGost interface=veth-gost root-dir=gost-root mountlists=MOUNT_GOST \
      cmd="-C /etc/gost/gost.yaml" start-on-boot=yes logging=yes memory-high=256M comment=$nhan
  :local cg [/container find where comment=$nhan]
  :set t 0
  :while (([/container get $cg stopped] != true) and ($t < 300)) do={ :delay 1s; :set t ($t + 1) }
  :if ([/container get $cg stopped] != true) do={
    :error "Tai image GOST qua 5 phut chua xong. Khi /container print thay stopped thi chay: /container start [find comment=\"gost-proj\"]"
  }
  /container start $cg
  :delay 3s

  :log info ($nhan . ": cai dat xong " . $pppoeCo . " proxy")
  :put "================================================================"
  :put ("XONG: " . $pppoeCo . " proxy (moi phien PPPoE mot proxy), cong " . $port . ". Quay them phien " . $pppoePrefix . "N sau nay: trang quan ly tu them proxy.")
  :put "Tu may trong LAN mo:  http://172.30.1.2:8080"
  :put "Lan dau trang hoi dat mat khau quan tri. Bam \"Xuat danh sach\" de lay proxy giao khach."
  :put "================================================================"
}
