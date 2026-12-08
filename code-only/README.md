# Code-only versions

These are the same five scripts as in the repository root with every comment removed.

| File | Lines here | Lines in the commented version |
|---|---|---|
| `S1_LoadClean.m` | 551 | 868 |
| `S2_Segment.m` | 1,213 | 1,690 |
| `S3_SurfacePatches.m` | 1,883 | 2,579 |
| `S4_MemberModel.m` | 1,592 | 2,273 |
| `S5_Verify.m` | 2,907 | 3,495 |

The executable code is identical to the commented scripts, statement for statement. Read the commented versions in the repository root for the purpose, inputs, outputs, settings and the reasoning behind each parameter.

Do not edit these files by hand. They are generated from the commented scripts:

```
python3 tools/strip_comments.py           # rewrite code-only/ from the commented scripts
python3 tools/strip_comments.py --check   # report whether code-only/ is up to date
```

The tool removes comments and blank lines, keeps one blank line in front of each function, and changes nothing else.
