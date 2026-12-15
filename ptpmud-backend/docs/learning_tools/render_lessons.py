from pathlib import Path
import sys, json
import win32com.client

root=Path(__file__).resolve().parents[2]
source=root/'docs/hoc-backend'
destination=root/'.local/learning-doc-review'
destination.mkdir(parents=True,exist_ok=True)
word=win32com.client.DispatchEx('Word.Application')
word.Visible=False
word.DisplayAlerts=0
if word.Documents.Count:
    raise RuntimeError('Unexpected existing documents; not touching user files.')
results=[]
try:
    for file in sorted(source.glob(sys.argv[1] if len(sys.argv)>1 else '*.docx')):
        print('Opening '+file.name,flush=True)
        doc=word.Documents.Open(FileName=str(file),ConfirmConversions=False,
               ReadOnly=True,AddToRecentFiles=False,Visible=False,OpenAndRepair=True,
               NoEncodingDialog=True)
        try:
            print('Exporting '+file.name,flush=True)
            doc.Repaginate()
            pdf=destination/(file.stem+'.pdf')
            doc.ExportAsFixedFormat(OutputFileName=str(pdf),ExportFormat=17)
            pages=doc.ComputeStatistics(2)
            print(f'{file.name}: {pages} pages',flush=True)
            results.append(dict(file=file.name,pages=pages))
        finally:
            doc.Close(SaveChanges=0)
finally:
    word.Quit()
(destination/'render-report.json').write_text(json.dumps(results,indent=2),encoding='utf-8')
