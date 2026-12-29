%title Changed contract
%about two versions of one contract, and only one is right
%group forensics
%let a = int 18 42
%let f = contract-@{int 100 900}.pdf
%log customer says 12 months, we say 36. both have a pdf with a signature
%cd ~/cases/contract
$ mkdir -p cases/contract && cd $_ && cp ~/inbox/ours.pdf ~/inbox/theirs.pdf . && sha256sum *.pdf | cut -c1-24,65- && ls -l *.pdf | awk '{print $5, $9}'
@{hex 24}  ours.pdf
@{hex 24}  theirs.pdf
18@{a}11 ours.pdf
@{calc 184211 + a * 377} theirs.pdf
$ diff <(pdftotext -layout ours.pdf -) <(pdftotext -layout theirs.pdf -)
%wait .3 .8
@{a}c@{a}
<   The agreement is valid for @{red 36 months} from the date of signature.
---
>   The agreement is valid for @{red 12 months} from the date of signature.
%thought one line in eleven pages. who changed it, them or us
$ for f in ours theirs; do echo "== $f"; pdfinfo $f.pdf | grep -E 'Creator|Producer|CreationDate|ModDate'; done
%wait .2 .6
== ours
Creator:         Writer
Producer:        LibreOffice 25.2
CreationDate:    @{ago 410d %a %b %e %H:%M:%S %Y}
== theirs
Creator:         Writer
Producer:        LibreOffice 25.2; @{yellow modified by PDFEditFree 4}
CreationDate:    @{ago 410d %a %b %e %H:%M:%S %Y}
ModDate:         @{red @{ago 9d %a %b %e %H:%M:%S %Y}}
%thought theirs was edited nine days ago. but do not judge too fast: does a pdf keep its old versions? often it does
$ for f in ours theirs; do printf '%s ' $f; grep -c -a '%%EOF' $f.pdf; done; grep -a -b -o '%%EOF' theirs.pdf
ours 2
theirs 3
%%EOF
%rep 1 .1 @{int 170000 176000}:%%EOF
%rep 1 .1 @{int 183000 184000}:%%EOF
%rep 1 .1 @{int 190000 199000}:%%EOF
%thought every time you save, it is added at the end. ours has two parts: written and signed. theirs has three. cut the last part off
$ python3 -c "
%+ d = open('theirs.pdf', 'rb').read()
%+ ends = [i + 6 for i in range(len(d)) if d[i:i + 5] == b'%' * 2 + b'EOF']
%+ for n, e in enumerate(ends, 1): open(f'theirs-v{n}.pdf', 'wb').write(d[:e]); print(n, e)"
%wait .2 .6
1 @{int 170000 176000}
2 18@{a}11
3 @{calc 184211 + a * 377}
$ cmp ours.pdf theirs-v2.pdf && echo identical
@{green identical}
%thought the second version inside their file is byte for byte ours. so theirs is ours, plus one change
$ pdfsig ours.pdf | grep -E 'Signer|Signing Time|Validation|Total'; echo ---; pdfsig theirs.pdf | grep -E 'Signer|Signing Time|Validation|Total'
%wait .8 2
  - Signer Certificate Common Name: @{p1}
  - Signing Time: @{ago 409d %b %e %Y %H:%M:%S}
  - Signature Validation: @{green Signature is Valid.}
  - Total document signed
---
  - Signer Certificate Common Name: @{p1}
  - Signing Time: @{ago 409d %b %e %Y %H:%M:%S}
  - Signature Validation: Signature is Valid.
  - @{red Not total document signed}
%thought "valid", says every reader with a green check mark. and one line below: but not for the whole document. nobody reads that line
$ qpdf --qdf --object-streams=disable theirs.pdf t.qdf 2>/dev/null; diff <(qpdf --show-xref theirs-v2.pdf) <(qpdf --show-xref theirs.pdf) | grep '^>' | head
%wait .4 1
> 14/0: uncompressed; offset = @{int 184300 185000}
> 61/0: uncompressed; offset = @{int 185100 189000}
$ qpdf --show-object=61 theirs.pdf | tr ' ' '\n' | grep -E '^/' | paste -sd' '
/Annots /Subtype /FreeText /Contents (valid for 12 months from) /BG /DA /Rect
%thought a white box with new text on top of the old text. they did not even change the sentence, it is still below it
$ pdftotext -layout -raw theirs-v3.pdf - | grep -c 'months from'; mutool draw -o p3.png -r 100 theirs.pdf 3 2>/dev/null && ls p3.png
%wait .4 1
2
p3.png
%thought two sentences on the same spot. i would rather not be the one who sent this
%thought was it on purpose? cannot see that. perhaps somebody tried out an editor. facts only
%vim report.md
# Two versions of @{f}

- Our file was signed by @{p1} on @{ago 409d %e %B %Y} and did not change since.
- The file of the customer contains our file completely, unchanged. After it
  one change was added, on @{ago 9d %e %B %Y}: a white box with "12 months" on
  page 3, on top of the text "36 months". The old text is still below it.
- The signature covers our part only, not the change.

Check it yourself: `pdfsig theirs.pdf` says "Not total document signed".

I do not know who made the change, or why.
%end
$ gpg --detach-sign --armor report.md && zip -q evidence.zip *.pdf report.md* && sha256sum evidence.zip | cut -c1-40
%wait 2 4
@{hex 40}
%notes
the signed version says 36 months. the other one = the same file + a white box from nine days ago
report signed, both files kept. @{first1} calls the customer, a lawyer can wait
tip for everybody: the green check mark says nothing about what was added later
%end
%shownotes
