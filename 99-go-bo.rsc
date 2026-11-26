# 99-go-bo.rsc - Go bo moi thu du an GOST da tao (theo comment "gost-proj")
# Thu muc gost-cfg, gost-root, gost-tmp, gpanel-cfg, gpanel-root tren Files thi xoa tay sau (con giu gost-root thi lan cai sau 03 tu xoa).
# Ket qua ghi vao /log (topic script): /log print where message~"gost-proj"
{
  :local nhan "gost-proj"
  # container GOST (comment gost-proj) va panel (comment gost-proj-panel)
  :foreach c in=[/container find where comment~"^gost-proj"] do={
    :do { /container stop $c } on-error={}
    # cho dung han (RouterOS 7.23: vai giay; bo qua neu da dung)
    :local i 0
    :while (([/container get $c stopped] != true) and ($i < 30)) do={ :delay 1s; :set i ($i + 1) }
    :do { /container remove $c } on-error={ :log warning ($nhan . ": khong xoa duoc container") }
    :set i 0
    :while (([:len [/container find where .id=$c]] > 0) and ($i < 30)) do={ :delay 1s; :set i ($i + 1) }
  }
  /container/mounts remove [find where comment=$nhan]
  /ip/firewall/filter remove [find where comment=$nhan]
  /ip/firewall/address-list remove [find where comment=$nhan]
  /ip/firewall/nat remove [find where comment=$nhan]
  /routing/rule remove [find where comment=$nhan]
  /ip/route remove [find where comment=$nhan]
  /routing/table remove [find where comment=$nhan]
  /interface/list/member remove [find where comment=$nhan]
  /interface/list remove [find where comment=$nhan]
  /ip/address remove [find where comment=$nhan]
  /interface/veth remove [find where comment=$nhan]
  /user remove [find where comment=$nhan]
  /user/group remove [find where comment=$nhan]
  :local con [:len [/container find where comment~"^gost-proj"]]
  :log info ($nhan . ": da go bo, con lai container=" . $con . " veth=" . [:len [/interface/veth find where comment=$nhan]])
  :put "Da go bo cac muc gost-proj."
}
