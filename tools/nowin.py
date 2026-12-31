import subprocess
import sys

if sys.platform == "win32" and not getattr(subprocess.Popen, "_nowin", False):
    _FLAG = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    _init = subprocess.Popen.__init__

    def _hidden(self, *args, **kw):
        kw["creationflags"] = kw.get("creationflags", 0) | _FLAG
        _init(self, *args, **kw)

    subprocess.Popen.__init__ = _hidden
    subprocess.Popen._nowin = True
