# The ADIF county table (issue 342)

`gen_adif_county_table.py` writes `tr4w/src/uADIFCountyTable.inc`, which
`tr4w/src/uADIFCounties.pas` compiles in and searches.

```
python -I tools/adif-counties/gen_adif_county_table.py <adifmt module>/adif/spec/enumerations.go
python tools/adif-counties/test_gen_adif_county_table.py
```

## Source and license

| | |
|---|---|
| Source | adifmt, github.com/flwyd/adif-multitool, `adif/spec/enumerations.go`, enumeration `Secondary_Administrative_Subdivision` |
| adifmt version | v0.1.23 |
| ADIF version | 3.1.8 (the file's header: released 2026-10-12) |
| License | Apache License 2.0, Copyright 2023 Google LLC. The notice is in the generated file's header and in `docs/THIRD_PARTY_NOTICES.md` |

## What the source holds: Alaska only

**The table has 58 rows, all DXCC 6 (Alaska), not the thousands issue 342
expected.** ADIF itself enumerates no other county: section III.B.22 of the
specification has one list, III.B.22.a (Alaska). For the United States (291,
"3068") and Hawaii (110, "5") it gives a count only and points to
countyhunter.com and FIPS 6-4; the Russian, Ukrainian, Japanese, New Zealand and
Spanish subdivisions are outside lists too. adifmt says the same in
`adif/spec/validate.go` ("This enum only has values defined for Alaska") and
accepts any county elsewhere.

So a US or Hawaii county name cannot be checked against ADIF. `uADIFCounties`
answers "not listed" for those, which is not "valid". A table for them needs
another source, which is NY4I's decision.

## One-time comparison with docs/ADIF_318_SPECIFICATION.md (2027-01-01)

- 58 rows in each; no code in one and not in the other.
- Code, name, Alaska judicial district and deleted flag agree on every row.
  25 rows are deleted.
- Every row's DXCC entity is 6.
- The name is the code after `AK,` on every row but one: code
  `AK,Skagway-Yakuta` has the name `Skagway-Yakutat`, in both. The CNTY value is
  the code, which is what the table keeps. The name and the judicial district
  are not kept.
- The 58 names typed into `uADIF.pas` before this table agreed with it; they are
  replaced by it.
