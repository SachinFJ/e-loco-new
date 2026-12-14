"""Build chapter/topic manifests from the original PDFs and their original page archives.
Run from the repo root with the two paths as arguments. Requires PyMuPDF.
"""
from pathlib import Path
import sys
import hashlib
import json
import re
from collections import defaultdict
import pymupdf as fitz
from surekh import lines, decode
from chapters import compose_chapter

base=Path('data/book-slices')
def load(slug,filename):
    global doc,book,root,original
    doc=fitz.open(filename)
    root=base/slug
    book=json.loads((root/'original.json').read_text(encoding='utf8'))
    assert hashlib.sha256(Path(filename).read_bytes()).hexdigest()==book['sourceHash']
    book['format']='topics'
    original={s['page']:s for c in book['chapters'] for s in c['slices']}
    for p in book['pages']:
        p['sourceMediaId']=original[p['number']]['blocks'][0]['mediaId']
    for ch in book['chapters']:
        ch['slices']=[]

def finish():
    sections=[s for c in book['chapters'] for s in c['slices']]
    blocks=[b for s in sections for b in s['blocks']]
    assert all(c['slices'] for c in book['chapters'])
    assert all(s['blocks'] for s in sections)
    assert set(b['page'] for b in blocks)==set(original)
    assert [b['page'] for b in blocks]==sorted(b['page'] for b in blocks)
    print(root.name,len(sections),'topics',len(blocks),'blocks',sum(b['type']=='table' for b in blocks),'tables',sum(b['type']=='image' for b in blocks),'figures')
    (root/'book.json').write_text(json.dumps(book,ensure_ascii=False,separators=(',',':')),encoding='utf8')

def topic(ch,page,en,hi=None,code=''):
    section=dict(page=page,title=en,titleHi=hi or en,depth=1,blocks=[])
    if code: section['code']=code
    ch['slices'].append(section)
    return section

def text(page,value,role=None):
    block=dict(type='text',page=page,text=value.strip())
    if role:block['role']=role
    return block

def figure(page,rect,alt):
    pdf=doc[page-1]
    bounds=fitz.Rect(rect)&pdf.rect
    scale=min(4,1560/max(bounds.width,bounds.height))
    data=pdf.get_pixmap(matrix=fitz.Matrix(scale,scale),clip=bounds).tobytes('jpg',jpg_quality=92)
    assert len(data)<1800*1024
    media=hashlib.sha256(data).hexdigest()
    (root/'media'/(media+'.jpg')).write_bytes(data)
    return dict(type='image',mediaId=media,page=page,alt=alt)

# Multiple numbered tips on a single slide, with separate, searchable titles.
extra={
 13:('Bogie isolation after repeated VCB attempts','बार-बार VCB प्रयास के बाद बोगी आइसोलेशन'),
 16:('Motor isolation messages in F04 and F05','F04 और F05 में मोटर आइसोलेशन संदेश'),
 25:('OHE failure and battery discharge','OHE फेल होना और बैटरी डिस्चार्ज'),
 26:('Fault message and acknowledgement','फ़ॉल्ट संदेश और पावती'),
 27:('Brake electronics and MCB 127.7','ब्रेक इलेक्ट्रॉनिक्स और MCB 127.7'),
 28:('P2 and P1 fault messages','P2 और P1 फ़ॉल्ट संदेश'),
 29:('Sanders and MR pressure','सैंडर और MR प्रेशर'),
 30:('VCD activation and MR pressure','VCD सक्रिय होना और MR प्रेशर'),
 31:('Air dryer and MR pressure','एयर ड्रायर और MR प्रेशर'),
 34:('CE shutdown and A-9 position','CE बंद करना और A-9 की स्थिति'),
 35:('VCD reset and A-9 position','VCD रीसेट और A-9 की स्थिति'),
 37:('WAG-9 traction effort and ZTEL','WAG-9 ट्रैक्शन एफर्ट और ZTEL'),
 45:('BL key operation','BL चाबी का संचालन'),
 46:('BPCS switch message','BPCS स्विच संदेश'),
 47:('Modified VCU and cab messages','मॉडिफाइड VCU और कैब संदेश'),
 50:('Regenerative brake failure','रीजेनरेटिव ब्रेक फेल'),
 51:('Repeated OCR operation','OCR का दोबारा काम करना'),
 53:('F0201P1 and F0301P1 messages','F0201P1 और F0301P1 संदेश'),
 54:('VCD reset times by locomotive','लोको के अनुसार VCD रीसेट समय'),
 56:('Loco and parking brakes before movement','लोको चलने से पहले लोको और पार्किंग ब्रेक'),
}

def quick(filename):
    load('three-phase-quick-tips',filename)
    number=0
    for ch in book['chapters']:
        for n in range(ch['from'],ch['to']+1):
            p=doc[n-1]
            images=p.get_image_info()
            top=min((i['bbox'][1] for i in images),default=540)
            if n==33:top=210
            if n==18:top=540
            labels=original[n]
            ls=lines(p)
            body=' '.join(r[4] for r in ls if r[1]<top-5).replace('\uf0d8','').strip()
            body=re.sub(r'([A-Z0-9])- (?=\d)',r'\1-',body)
            parts=re.split(r'(?<!\S)('+str(number+1)+r'|'+str(number+2)+r'|'+str(number+3)+r')\.(?=[ A-Za-z])',body)
            if n==1:
                cover=text(n,body,'caption')
                continue
            elif len(parts)>1:
                for i in range(1,len(parts),2):
                    number+=1
                    assert int(parts[i])==number,(n,body)
                    en,hi=extra.get(number,(labels['title'],labels['titleHi']))
                    section=topic(ch,n if number>1 else 1,f'{number:02} · {en}',f'{number:02} · {hi}')
                    if number==1:section['blocks'].append(cover)
                    if i==1 and parts[0].strip():section['blocks'].append(text(n,parts[0],'heading'))
                    for part in re.split(r'(?=If the loco is | [abc]\) )',parts[i+1]):
                        if part.strip():section['blocks'].append(text(n,part))
            else:
                assert n in [3,5,23,24,31,32,33,41],(n,body)
                section['blocks'].append(text(n,body))
            if images:
                area=(372,0,690,504) if n==18 else (0,max(0,top-2),720,540)
                section['blocks'].append(figure(n,area,labels['title']))
                caption=' '.join(r[4] for r in ls if r[1]>=top-5)
                if caption: section['blocks'].append(text(n,caption,'caption'))
            section['keywords']=(section.get('keywords','')+' '+labels['title']+' '+labels['titleHi']).strip()
    assert number==64
    finish()

def grouped(texts):
    """Join soft line wraps, keeping numbered steps and paragraphs separate."""
    result=[]
    for line in texts:
        if not line: continue
        if not result or re.match(r'^(\d{1,2}[.)]|[a-zA-Zअ-ब][.)]|[ivx]+[.)]|•|नोट|Note)\s*([^\d]|$)',line):
            result.append(line)
        else: result[-1]+=' '+line
    return result

def table_rows(p,table):
    # Sort individual glyphs into cells before decoding. PDF lines can span two columns.
    cells=[(i,j,fitz.Rect(cell)) for i,row in enumerate(table.rows) for j,cell in enumerate(row.cells) if cell]
    values=defaultdict(list)
    for x,y,s in pieces(p,[r for _,_,r in cells],table.bbox):
        for i,j,r in cells:
            if (x,y) in r:
                values[i,j].append(s)
                break
    return [[' '.join(values[i,j]) for j,_ in enumerate(row.cells)] for i,row in enumerate(table.rows)]

def pieces(p,cells,bounds):
    area=fitz.Rect(bounds)
    for block in p.get_text('rawdict',flags=fitz.TEXTFLAGS_RAWDICT&~fitz.TEXT_PRESERVE_IMAGES)['blocks']:
        for line in block['lines']:
            grouped_chars=defaultdict(list)
            for span in line['spans']:
                for c in span['chars']:
                    a,b,r,d=c['bbox']
                    x,y=(a+r)/2,(b+d)/2
                    if (x,y) not in area:continue
                    for i,cell in enumerate(cells):
                        if (x,y) in cell:
                            grouped_chars[i].append((x,y,c['c'],span['font']))
                            break
            for chars in grouped_chars.values():
                raw=''.join(c[2] for c in chars)
                if not raw.strip():continue
                value=decode(raw,'Bold' in chars[0][3]) if any('Surekh' in c[3] for c in chars) else raw.strip()
                yield chars[0][0],chars[0][1],value.replace('\uf0b7','•').replace('\uf0b1','±')


def fault_rows(p):
    borders=defaultdict(list)
    for d in p.get_drawings():
        rect=d['rect']
        if rect.height>4 and rect.width<2:
            borders[round(rect.y0),round(rect.y1)].append(rect.x0)
    rows=[]
    for (y,bottom),edges in sorted(borders.items()):
        if len(edges)<7:continue
        edges=sorted(set(round(x) for x in edges))
        if p.number==238 and 228 in edges:edges.remove(228)
        if len(edges)>7: edges=[a for j,a in enumerate(edges) if not j or a-edges[j-1]>3]
        assert len(edges)==7,(p.number+1,edges)
        cells=[fitz.Rect(a,y,b,bottom) for a,b in zip(edges,edges[1:])]
        cols=[[] for _ in cells]
        for x,_,s in pieces(p,cells,(edges[0],y,edges[-1],bottom)):
            j=next(i for i,c in enumerate(cells) if c.x0<=x<c.x1)
            cols[j].append(s)
        rows.append((y,bottom,cols))
    for x,y,r,b,t,bo,sz in lines(p):
        if not any(top<=(y+b)/2<=end for top,end,_ in rows):
            yield y,t
    for y,_,cols in rows:
        if 'Fault' not in ' '.join(cols[1]):yield y,cols


def faults(ch):
    """Follow the printed table borders across sheets. Empty fault cells continue
    the active fault, including the second message for an isolated subsystem."""
    pending=[text(175,'दोष निवारण निर्देशिका','heading')]
    subsystem=''
    section=None
    for n in range(176,295):
        for _,row in sorted(fault_rows(doc[n-1])):
            if isinstance(row,str):
                if row=='3':continue  # stray type outside the table on PDF 242
                if re.match(r'SS\s*\d',row):
                    subsystem=row
                elif row.startswith(('Auxiliary Converter','(')) or n==254:
                    pending.append(text(n,row,'heading'))
                elif n!=255:
                    section['blocks'].append(text(n,row))
                continue
            ss,code,msg,lamps,effect,action=row
            if ss or code:
                key=''.join(code).replace(' ','')
                if key:assert re.fullmatch(r'F\d{4}P\d',key)
                name=key or ' '.join(b['text'] for b in pending)
                assert name
                section=topic(ch,pending[0]['page'] if pending else n,name,code=key)
                section['blocks'].extend(pending)
                pending=[]
                section['blocks'].append(text(n,subsystem+' · '+' '.join(ss),'system'))
            for role,parts in [('message',msg),('lamp',lamps),('effect',effect),('action',action)]:
                if parts: section['blocks'].append(text(n,'\n'.join(grouped(parts)),role))
    assert not pending
    for s in ch['slices']:
        if not s.get('code'): continue
        message=' '.join(b['text'] for b in s['blocks'] if b.get('role')=='message')
        core=re.sub(r'^.*?SS\s*\d+\s*:\s*','',message,count=1)
        match=re.search(r'\b[A-Z]{2,}(?=[A-Z0-9 /(),.:-])',core)
        if match:
            heading=re.split(r'\s+[A-Z]?[a-z]|F\d{4}P\d',core[match.start():],maxsplit=1)[0]
            heading=re.sub(r'\s+[A-Z]$','',heading).strip(' :.,')
            if len(heading)>=5:
                s['title']=s['titleHi']=s['code']+' · '+heading[:115]
        if 'IGBT लोको पर)' in s['title'] or s['title']==s['code']:
            name=re.sub(r'^(Traction Bogie [12]|Hotel Load|Auxiliaries HB [12])\s+','',core)
            name=re.split(r' Reduced Traction| F\d{4}P\d| Normal operation| Hotel load (?:not|will)| Try to close| For uncoupling| Speed ',name)[0].strip('. ')
            s['title']=s['titleHi']=s['code']+' · '+name
        s['title']=s['titleHi']=re.sub(r' (TE/BE|TE|VCB)$','',s['title'])
    assert len(ch['slices'])==172

# Individual diagrams may be encoded as dozens of contiguous JPEG strips.
def illustrations(p,n):
    regions=[]
    for info in sorted(p.get_image_info(),key=lambda i:i['bbox'][1]):
        r=fitz.Rect(info['bbox'])&p.rect
        if not r.is_empty:
            if regions and r.y0<=regions[-1].y1+3:
                regions[-1]|=r
            else:regions.append(r)

    return regions

def manual_parts(p,n):
    ls=lines(p)
    events=[]
    if n==72:
        # Reconstruct the two sparse contactor matrices from their printed grid.
        rows=[['']*10 for _ in range(5)]
        rows[0][0]='कांटेक्टर्स'
        second=[['']*10 for _ in range(2)]
        for x,y,r,b,t,bo,size in ls:
            if 85<y<244:
                row=sum(y>=k for k in [104,146,178,210])
                col=sum(x>k for k in [70,104,132,162,190,219,248,284,321])
                rows[row][col]=(rows[row][col]+' '+(t.replace(' ','') if row==0 else t)).strip()
            if 250<y<275:events.append((y,text(n,t,'heading')))
            if y>299:
                if y<317:
                    second[0][sum(x>k for k in [90,120,148,178,206,234,263,291,320])]=t
                else:
                    if x<90:second.append(['']*10)
                    second[-1][sum(x>k for k in [90,120,148,178,206,234,263,291,320])]=t.replace(' ','')
        assert all(all(row) for row in rows)
        events.extend([(77,dict(type='table',page=n,rows=rows)),(284,dict(type='table',page=n,rows=second))])
    tables=p.find_tables().tables if len(p.get_drawings())>=40 and n!=72 else []
    for t in tables:
        rows=[row for row in table_rows(p,t) if any(row)]
        assert any(any(row) for row in rows)
        events.append((t.bbox[1],dict(type='table',page=n,rows=rows)))
    for rect in illustrations(p,n):
        events.append((rect.y0,figure(n,rect,f'मूल चित्र · {n-8}')))
    for x,y,r,b,t,bo,size in ls:
        if any(tab.bbox[1] <= (y+b)/2 <=tab.bbox[3] and x<tab.bbox[2] and r>tab.bbox[0] for tab in tables):continue
        if n==72 and y>72:continue
        if n==141 or n==142:
            if re.match(r'SS\s*\d+',t):bo=False
            if t.isascii():bo=False
        if n==143 and t.startswith('Information'):bo=False
        events.append((y,(t,bo,x)))
    return [event for _,event in sorted(events,key=lambda pair:pair[0])]

def chapter_body(ch):
    section=None
    chapter=ch['number']
    for n in range(ch['from'],ch['to']+1):
        events=manual_parts(doc[n-1],n)
        if chapter==0:
            section=topic(ch,n,original[n]['title'],original[n]['titleHi'])
        plain=[]
        def flush():
            for para in grouped(plain):
                section['blocks'].append(text(n,para))
            plain.clear()
        for j,item in enumerate(events):
            if isinstance(item,dict):
                flush()
                section['blocks'].append(item)
                continue
            value,bold,x=item
            label=value.strip(' :-•')
            start=bold and 3<=len(label)<=85 and not re.match(
                r'^(अध्याय|नोट|टिप्पणी|उदाहरण|स्थिति|सेट स्थिति|ट्रिप स्थिति|इस स्वीच|यदि|आयसोलेट करने|कार्यवाही|[अ-ब][)])',label)
            if chapter==0:start=False
            if chapter==18:start=bold and bool(re.match(r'^[1-8]\.\s',label))
            if n in (11,12,13,14,15) and re.match(r'^\d+\.\s',label):
                start=True
                label=label.split(' - ')[0]
                if len(label)>72:label=label[:72].rsplit(' ',1)[0]+'…'
            if n in (148,149,150,151,152,153) and j==0:
                start=True
                label={148:'होम स्क्रीन',149:'स्टेटस कोड',150:'Loco 2',151:'Diagnosis Tab',152:'सब सिस्टम आयसोलेशन',153:'Process Info Tab'}[n]
            if n==67 and j==0:start=True
            if n in (38,41,43) and start and not re.match('^(SB|HB)',label):
                label=('HB-1' if n==38 and j<38 else 'HB-2' if n==38 else 'SB-1' if n==41 else 'SB-2')+' · '+label
            if n in (63,64) and label.startswith('WA'): label+=' · ट्रैक्शन मोटर'
            if n==45 and j==0:
                label='मॉडिफाइड बोगी आइसोलेशन'
                start=True
            if n==108 and j==2:start=False
            if n==108 and j==1:label=ch['titleHi']
            if n in (129,131,132) and 'मेक' in value:label='MCB · '+label
            if section is None:
                section=topic(ch,n,ch['title'],ch['titleHi'])
            if start:
                flush()
                # Replace a chapter-only stub with its first real heading.
                if not any(b.get('role')!='heading' for b in section['blocks']) and section['page']==n:
                    section['title']=section['titleHi']=label
                else:
                    section=topic(ch,n,label)
            if bold:
                flush()
                section['blocks'].append(text(n,value,'heading'))
            else:
                plain.append(value)
        flush()
    for s in ch['slices']:
        if s['title']==s['titleHi'] and s['title']==ch['titleHi']:
            s['title']=ch['title']
        for b in s['blocks']:
            if b['type']=='image':
                b['alt']=s['titleHi']+' · '+str(b['page']-8)

def manual(filename):
    load('three-phase-hindi-manual',filename)
    for ch in book['chapters']:
        ch['number']-=1
        if ch['number']==17:faults(ch)
        else:chapter_body(ch)
        compose_chapter(ch)
    finish()

if __name__=='__main__':
    quick(sys.argv[1])
    manual(sys.argv[2])
