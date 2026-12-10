# ssconvert inside OSSys (run.ts beside this file runs it in bash). Prints a line per check, "FAIL ..." for each
# that fails, and "ok" at the end if none did.
export PATH=/usr/bin:/bin HOME=/home
cd /tmp
fails=0
check() { # check <what> <expected> <got>
  if [ "$2" = "$3" ]; then echo "  $1: as expected"; else echo "FAIL $1: expected [$2], got [$3]"; fails=$((fails + 1)); fi
}
t() { local s=$EPOCHREALTIME; "$@"; local r=$?; echo "  ($(( (${EPOCHREALTIME/./} - ${s/./}) / 1000 )) ms: ${*: -1})"; return $r; }

echo "exporters: $(ssconvert --list-exporters 2>&1 | sed -n 's/^\([^ |]*:[^ |]*\).*/\1/p' | tr '\n' ' ')"
echo "importers: $(ssconvert --list-importers 2>&1 | sed -n 's/^\([^ |]*:[^ |]*\).*/\1/p' | tr '\n' ' ')"

printf 'name,count,price\napples,3,0.5\npears,4,1.25\n' > in.csv
t ssconvert in.csv in.gnumeric 2>err.txt || cat err.txt
for f in xlsx xls ods; do
  t ssconvert in.gnumeric "in.$f" 2>err.txt || cat err.txt
  t ssconvert "in.$f" "back-$f.csv" 2>err.txt || cat err.txt
  check "CSV -> .gnumeric -> $f -> CSV" "$(cat in.csv)" "$(cat "back-$f.csv" 2>/dev/null)"
done

# Formulas, in Gnumeric's own XML (uncompressed), computed when exported.
cat > sum.gnumeric <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<gnm:Workbook xmlns:gnm="http://www.gnumeric.org/v10.dtd">
  <gnm:SheetNameIndex><gnm:SheetName>Sheet1</gnm:SheetName></gnm:SheetNameIndex>
  <gnm:Sheets>
    <gnm:Sheet>
      <gnm:Name>Sheet1</gnm:Name>
      <gnm:MaxCol>1</gnm:MaxCol>
      <gnm:MaxRow>3</gnm:MaxRow>
      <gnm:Cells>
        <gnm:Cell Row="0" Col="0" ValueType="40">2</gnm:Cell>
        <gnm:Cell Row="1" Col="0" ValueType="40">3</gnm:Cell>
        <gnm:Cell Row="2" Col="0" ValueType="40">5</gnm:Cell>
        <gnm:Cell Row="3" Col="0">=SUM(A1:A3)*2</gnm:Cell>
        <gnm:Cell Row="3" Col="1">=ROUND(SQRT(A4)+STDEV(A1:A3),3)</gnm:Cell>
      </gnm:Cells>
    </gnm:Sheet>
  </gnm:Sheets>
</gnm:Workbook>
EOF
t ssconvert --recalc sum.gnumeric sum.csv 2>err.txt || cat err.txt
check "=SUM(A1:A3)*2 and =ROUND(SQRT(A4)+STDEV(A1:A3),3)" "20,6" "$(sed -n 4p sum.csv 2>/dev/null)"
t ssconvert sum.gnumeric sum.xlsx 2>err.txt || cat err.txt
t ssconvert --recalc sum.xlsx sum-xlsx.csv 2>err.txt || cat err.txt
check "the formulas through XLSX" "20,6" "$(sed -n 4p sum-xlsx.csv 2>/dev/null)"

# A sheet in Arial, which the image has not got: through XLSX to PDF, its text is set in Liberation Sans, the font
# made to Arial's metrics (fontconfig's alias, components/ossys-lgpl/ports/gtk3/runtime.sh), so columns and pages keep their sizes.
sed -e 's|<gnm:MaxRow>3</gnm:MaxRow>|&<gnm:Styles><gnm:StyleRegion startCol="0" startRow="0" endCol="255" endRow="65535"><gnm:Style Format="General"><gnm:Font Unit="11" Bold="0" Italic="0" Underline="0" StrikeThrough="0" Script="0">Arial</gnm:Font></gnm:Style></gnm:StyleRegion></gnm:Styles>|' \
  sum.gnumeric > arial.gnumeric
t ssconvert arial.gnumeric arial.xlsx 2>err.txt || cat err.txt
t ssconvert arial.xlsx arial.pdf 2>err.txt || cat err.txt
check "an XLSX in Arial printed in Liberation Sans" "yes" "$(grep -aq 'LiberationSans' arial.pdf && echo yes || echo no)"

[ $fails = 0 ] && echo ok
