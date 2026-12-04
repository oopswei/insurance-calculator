"""預設只預覽；加 --apply 才寫入。Service role key 僅供本機安全環境使用。"""
import argparse,csv,json,os,hashlib
from pathlib import Path
from dotenv import load_dotenv
from supabase import create_client
FIELDS=['商品名稱','項目類型','分類','項目編號','項目名稱','給付等級或倍數','對應倍數']
DB={'商品名稱':'product_name','項目類型':'item_type','分類':'classification','項目編號':'item_code','項目名稱':'item_name','給付等級或倍數':'benefit_level','對應倍數':'benefit_multiple'}
def read_csv(path):
    raw=Path(path).read_bytes(); text=None
    for enc in ('utf-8-sig','cp950','big5'):
        try:text=raw.decode(enc);break
        except UnicodeDecodeError:pass
    if text is None:raise ValueError('無法辨識 CSV 編碼，請另存 UTF-8。')
    rows=list(csv.DictReader(text.splitlines()))
    if not rows:raise ValueError('CSV 沒有資料')
    missing=[x for x in FIELDS if x not in (rows[0].keys() if rows else [])]
    if missing:raise ValueError('缺少欄位：'+','.join(missing))
    out=[]
    for r in rows:
        x={DB[k]:(r.get(k) or '').strip() for k in FIELDS}
        x['benefit_multiple']=float(x['benefit_multiple']) if x['benefit_multiple'] else None
        if not x['product_name'] or not x['item_name']:continue
        out.append(x)
    return out
def key(x):return tuple(str(x.get(DB[k]) or '') for k in FIELDS[:5])
def main():
    ap=argparse.ArgumentParser();ap.add_argument('csv');ap.add_argument('--apply',action='store_true',help='確認預覽後才加此參數正式匯入');ap.add_argument('--yes',action='store_true',help='搭配 --apply 略過互動確認');a=ap.parse_args()
    load_dotenv(Path(__file__).with_name('.env'))
    rows=read_csv(a.csv)
    url=os.getenv('SUPABASE_URL');secret=os.getenv('SUPABASE_SERVICE_ROLE_KEY')
    if not url or not secret:raise SystemExit('請設定 importer/.env 的 SUPABASE_URL 與 SUPABASE_SERVICE_ROLE_KEY')
    sb=create_client(url,secret);existing=[];start=0
    while True:
        part=sb.table('surgery_items').select('*').range(start,start+999).execute().data
        existing+=part
        if len(part)<1000:break
        start+=1000
    m={key(x):x for x in existing};add=change=same=0;pending=[]
    for x in rows:
        old=m.get(key(x))
        if old is None:add+=1;pending.append(x)
        elif any(str(x.get(k) or '')!=str(old.get(k) or '') for k in DB.values()):change+=1;pending.append(x)
        else:same+=1
    report={'csv_rows':len(rows),'insert':add,'update':change,'unchanged':same,'not_deleted':True}
    Path('surgery-import-preview.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps(report,ensure_ascii=False,indent=2))
    if not a.apply:print('預覽模式，資料庫未修改。確認後請加 --apply。');return
    if not a.yes and input('確認正式匯入以上新增／修改資料？輸入 YES：').strip()!='YES':print('取消，未寫入。');return
    for i in range(0,len(pending),500):sb.table('surgery_items').upsert(pending[i:i+500],on_conflict='product_name,item_type,classification,item_code,item_name').execute()
    print(f'完成：新增／更新 {len(pending)} 筆；未變更 {same} 筆；未刪除任何資料。')
if __name__=='__main__':main()
