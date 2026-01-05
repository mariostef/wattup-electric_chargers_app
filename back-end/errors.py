from datetime import datetime


def error_log(call: str, return_code: int, error: str, debuginfo: str = "", originator: str = "server") -> dict:
    return {
        "call": call,
        "timeref": datetime.now().strftime("%Y-%m-%d %H:%M"),
        "originator": originator,
        "return_code": return_code,
        "error": error,
        "debuginfo": debuginfo
    }
