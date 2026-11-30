# MCP execute 传参缺陷

`mcp__*__execute` 传 `parameters` 字典时，部分键会被当成值，带参过程调用可能失败。

- 只读时用 `procedure` 读源码即可。
- 真要写数据，用一次性直连脚本（`.venv/Scripts/python.exe`），执行前确认库和环境，执行后删脚本。
- 不要把写操作塞进工作台会话。
