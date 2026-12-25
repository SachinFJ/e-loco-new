"""Build the private Traffic Ref Hindi Notes edition (ZRTI Bhusawal).

Run with PyMuPDF installed. The printed index has stale page numbers.
Starts are (physical PDF page, baseline) so two chapters can share a page.
"""
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path
import pymupdf as fitz

EDITION = '86dbbd346bc6ce1c460d6a64985432d842475082e4ec06696abb52c106f82824'
ROOT = Path('data/book-slices/traffic-hindi-notes')
OUTLINE = [
    (4, 0, 'महत्वपूर्ण परिभाषाएँ', 'Important definitions'),
    (10, 0, 'सिगनल', 'Signals'),
    (27, 185, 'खराब सिगनल', 'Defective signals'),
    (39, 380, 'अधिकार पत्र', 'Authorities and forms'),
    (47, 0, 'गाड़ी संचालन पद्धतियाँ', 'Systems of working'),
    (52, 0, 'शंटिंग', 'Shunting'),
    (56, 0, 'गाड़ियों की गति', 'Train speeds'),
    (60, 0, 'हेड लाइट, फ्लैशर लाइट और मार्कर लाइट', 'Headlights, flasher lights and marker lights'),
    (63, 0, 'गाड़ी को धकेलना और पुशिंग बैक', 'Pushing back'),
    (67, 0, 'माल और कोचिंग परिचालन सूचना प्रणाली', 'Freight and coaching operations · FOIS / COIS'),
    (71, 0, 'एंटी कॉलिजन डिवाइस (ACD)', 'Anti-collision device (ACD)'),
    (72, 0, 'बड़े आयाम के प्रेषण और मार्शलिंग', 'Over-dimensional consignments and marshalling'),
    (84, 0, 'पृथक्करण और इंटरलॉकिंग', 'Isolation and interlocking'),
    (89, 0, 'गाड़ियों को लेना और रवाना करना', 'Reception and despatch of trains'),
    (97, 320, 'खराब काँटे', 'Defective points'),
    (100, 0, 'दोहरी लाइन पर अस्थायी इकहरी लाइन का संचालन', 'Temporary single line working (TSL)'),
    (104, 0, 'दोहरी लाइन पर संपूर्ण संचार व्यवस्था भंग होना', 'Total communication failure · Double line'),
    (107, 0, 'इकहरी लाइन पर संपूर्ण संचार व्यवस्था भंग होना', 'Total communication failure · Single line'),
    (112, 0, 'स्वचालित ब्लॉक क्षेत्र में असामान्य संचालन', 'Abnormal working in automatic block sections'),
    (120, 0, 'गाड़ी विखंडन और गाड़ी विभाजन', 'Train parting and train dividing'),
    (126, 0, 'अवरोधित ब्लॉक सेक्शन में सहायता इंजन', 'Assisting engine in an obstructed block section'),
    (129, 0, 'ब्लॉक सेक्शन में गाड़ी का विलंब', 'Train delays in a block section'),
    (130, 0, 'टॉवर वैगन का संचालन', 'Tower wagon working'),
    (131, 0, 'सामग्री गाड़ी का संचालन', 'Material train working'),
    (135, 0, 'ट्रॉली, मोटर ट्रॉली और लॉरी', 'Trolleys, motor trolleys and lorries'),
    (144, 0, 'ट्रैक अनुरक्षण मशीनों का संचालन', 'Track maintenance machines'),
    (149, 0, 'मानसून पेट्रोलिंग और ट्रैक में खराबी', 'Monsoon patrolling and track defects'),
    (153, 0, 'दुर्घटना और आपदा प्रबंधन', 'Accidents and disaster management'),
    (165, 0, 'ब्लॉक उपकरण, घंटी संकेत और इंजन सीटी कोड', 'Block instruments, bell signals and whistle codes'),
    (175, 0, 'बिना ब्रेक यान के गाड़ी का संचालन', 'Working trains without a brake van'),
    (178, 0, 'गार्ड और लोको पायलट का निजी सामान', 'Personal stores of guards and loco pilots'),
    (181, 0, 'ग्रेडिएंट पर गाड़ी खड़ी होने पर कार्रवाई', 'Trains stopped on a gradient'),
    (183, 0, 'बचाव के नियम', 'Protection rules'),
    (185, 175, 'उपनगरीय गाड़ियों के लिए टी.एस.आर.', 'Suburban trains · Traction Subsidiary Rules'),
    (201, 135, 'संक्षिप्त शब्द और उनके अर्थ', 'Abbreviations'),
]

# Glyph substitutions in the embedded F2/F6 font encodings. Vowel signs and
# reph occur in visual order. Do not apply standard Unicode normalization first.
GLYPHS = dict(zip('᭍᭎᭏᭐᭒᭔᭛᭜᭝᭟᭠᭡᭢᭣᭥᭨᭪᭬᭫᭭᭮', [x+'्' for x in 'कखगघचजणतथधनपफबमलवशषसह'], strict=True))
GLYPHS.update(dict(zip('ᮓᮕᮖᮝᮟᮢᮣᮤᮧᮩᮬᮯ᮰᮲', [x+'्र' for x in 'कगघटडतथदपबमवशस'], strict=True)))
GLYPHS.update(dict(zip('ᲥᲦᲨᲬᲯᲵᲹᲽ᳄᳇᳍᳎᳖᳙᳜᳞᳟᳒᳡᳣᳥᳧ᳫ᳭',
    'क्क क्त ग्न च्च ज्ज ट्ट ठ्य ड्य द्र द्व द्ध द्द द्य न्न प्त म्न व्य श्च श्व श्ल ष्ट ष्ठ स्त्र ह्य'.split(), strict=True)))
GLYPHS.update({
    'ᭃ':'क्ष','᭄':'ज्ञ','᭯':'क्ष्','ᮆ':'फ़्','᮴':'क्षर','᯦':'त्र्','ᱟ':'हु','ᱠ':'हू','ᱧ':'रु','ᱨ':'रू','ᱫ':'त्त',
    'ᭅ':'@','ᱭ':'ीं','ᱮ':'ी@','ᱶ':'ें','ᱷ':'े@','ᱸ':'े@ं','ᱹ':'ैं','ᱼ':'ाँ','ᲂ':'ों','ᲃ':'ो@','ᲄ':'ो@ं','ᲅ':'ौं',
    'ᲊ':'ईं','᲍':'एँ','Ა':'ओं','ᳯ':'ि','ᳰ':'ि','ᳱ':'ी','ᳲ':'#','ᳳ':'#','᳴':'#','ᳶ':'~','᳷':'~','᳸':'~',
    'ᳺ':'^','᳻':'^','᳼':'^','':'•','':'•','':'•','':'✓','':'✗','ﾠ':' ',
})
BASE = r'[क-हक़-य़](?:़)?(?:्[क-हक़-य़]़?)*'
def decode(s):
    s = re.sub(r'\s*\.?◌', '', s)
    s = re.sub(r'᳞\s+(?=व|ि)', '᳞', s)
    s = re.sub(r'᳟\s+(?=ा|त)', '᳟', s)
    s = s.replace('मा᭐यम','मा᭟यम').translate(str.maketrans(GLYPHS))
    s = re.sub(r' +([ाी-ौँं@])',r'\1',s)
    s = s.replace('पदाथ- (SR 4.28-5)@', 'पदाथ@- (SR 4.28-5)').replace('-@','@-')
    s = re.sub(r'्\s+([क-हक़-य़])',r'्\1',s)
    s = re.sub('([ि#~^])('+BASE+')',lambda m:
          ('र्' if m[1] in '~^' else '')+m[2]+'ि'+('ं' if m[1] in '#^' else ''),s)
    s = re.sub('('+BASE+'[ा-ौँं]*)@',r'र्\1',s)
    for old,new in [('दैारान','दौरान'),('हेै','है'),('आर्डरिेंग','आर्डरिंग'),('पहुॅ','पहुँ'),('पूॅछ','पूँछ')]:
        s=s.replace(old,new)
    return ' '.join(s.split())

def runs(p):
    rows=[]
    # Bold runs are painted twice. get_text('dict') drops several zero-width
    # ligatures. Use the paint stream, checking glyph coverage against raw text.
    glyphs={}
    for sp in p.get_texttrace():
        chars=[]
        for u,g,(x,y),_ in sp['chars']:
            c=chr(u if u!=65533 else g)
            if (x,y,c) in glyphs:continue
            glyphs[x,y,c]=c
            chars.append(c)
        if not chars or y<=51 or y>=536:continue
        rows.append((y,sp['bbox'][0],sp['bbox'][2],''.join(chars),'Bold' in sp['font'],sp['size']))
    counts=lambda s:Counter(c for c in s if not c.isspace())
    assert counts(glyphs.values())==counts(p.get_text()),p.number+1
    groups=[]
    for item in sorted(rows):
        if not groups or item[0]-groups[-1][0][0]>2.1:groups.append([])
        groups[-1].append(item)
    for group in groups:
        group=sorted(group,key=lambda sp:sp[1])
        text='';right=-1;bold=total=0;size=0;left=1000
        for y,x,x1,t,is_bold,h in group:
            if x>right+2.7 and text and not text.endswith(' '):text+=' '
            text+=t
            right=x1
            if t.strip():
                left=min(left,x)
                size=max(size,h)
                total+=len(t.strip())
                if is_bold:bold+=len(t.strip())
        if text.strip():
            yield round(group[0][0]),round(left),round(right),round(size),round(100*bold/max(total,1)),decode(text)

# Original grids have merged cells, diagrams, stacked formulas and signalling
# codes. Keep the vector layout for reading and index their text separately.
GRIDS = {
    10:[(186,501)], 11:[(234,532)], 12:[(344,455)], 46:[(76,265)],
    72:[(149,386)], 73:[(118,471)], 79:[(79,489)], 86:[(175,467)],
    87:[(54,215),(247,518)], 88:[(54,184)], 159:[(219,524)], 160:[(54,90)],
    165:[(77,526)], 166:[(54,422)], 170:[(92,534)], 171:[(54,521)],
    172:[(54,528)], 173:[(54,532)], 174:[(54,274)], 188:[(352,516)],
    189:[(54,334)], 195:[(303,534)], 196:[(54,517)], 197:[(54,163),(281,518)],
    198:[(54,514)], 199:[(54,524)]
}
def render(doc):
    media=ROOT/'media'
    media.mkdir(exist_ok=True)
    def save(page,scale,clip=None):
        data=page.get_pixmap(matrix=fitz.Matrix(scale,scale),clip=clip).tobytes('jpg',jpg_quality=89)
        assert len(data)<1800*1024
        key=hashlib.sha256(data).hexdigest()
        (media/(key+'.jpg')).write_bytes(data)
        return key
    pages=[];figures={}
    for i,p in enumerate(doc,1):
        pages.append(dict(number=i,sourceMediaId=save(p,2.5),printed=i,figureOnly=False,needsReview=False))
        for top,bottom in GRIDS.get(i,[]):
            left=min(d['rect'].x0 for d in p.get_drawings()) if i not in (12,46) else 60
            right=max(d['rect'].x1 for d in p.get_drawings()) if i not in (12,46) else 420
            figures[f'{i}-{top}']=save(p,4,fitz.Rect(left-4,top,right+4,bottom))
    (ROOT/'images.json').write_text(json.dumps(dict(pages=pages,figures=figures)))

POINT=re.compile(r'^(?:[•✓✗]|\(?[0-9]{1,3}[.)](?!\d)|\(?[a-zA-Zअ-ह][.)](?![A-Za-z])|\(?[ivxlIVXL]{2,6}[.)]|नोट\s*[-:]|टिप्पणी|T[/ ](?:[A-Z] )?\d{3,})')
def compose(src):
    index=json.loads((ROOT/'images.json').read_text())
    chapters=[]
    for i,(start,_,hi,en) in enumerate(OUTLINE,1):
        to=203 if i==len(OUTLINE) else OUTLINE[i][0]-(not OUTLINE[i][1])
        topic=dict(title=en,titleHi=hi,depth=1,page=start,blocks=[],
                   keywords='Traffic Ref Hindi Notes यातायात ट्रैफिक ZRTI Bhusawal'+(
                       ' सिग्नल सिगनल' if i in (2,3) else ' ACF D/L S/L' if i in (17,18) else ''))
        chapters.append({'number':i,'title':en,'titleHi':hi,'from':1 if i==1 else start,'to':to,'slices':[topic]})
    # The first three pages are the printed index. Replaced in the reader by
    # the navigable outline, kept in full in the archive.
    first=chapters[0]['slices'][0]
    first['page']=1
    for n in (1,2,3):
        first['blocks'].append(dict(type='text',page=n,role='chapter',
            text='अनुक्रमणिका · '+', '.join(item[2] for item in OUTLINE[{1:0,2:12,3:26}[n]:{1:12,2:26,3:34}[n]])))
    used=set()
    last=None
    for line in (ROOT/'lines.txt').read_text().splitlines():
        *numbers,s=line.split(' ',6)
        n,y,x,r,h,b=map(int,numbers)
        if n<4:continue
        i=max(j for j,item in enumerate(OUTLINE) if item[:2]<=(n,y))
        topic=chapters[i]['slices'][0]
        blocks=topic['blocks']
        assert s and not re.search(r'[\u1b00-\u1cff@~#\uf000-\uf8ff\x00]',s),line
        if re.fullmatch(r'[*\s]{3,}',s):
            last=None
            continue
        rect=next((top for top,bottom in GRIDS.get(n,[]) if top<=y<=bottom),None)
        if rect:
            grid=f'{n}-{rect}'
            if grid not in used:
                blocks.append(dict(type='image',page=n,mediaId=index['figures'][grid],
                                   alt=topic['titleHi']+' · सारणी'))
                blocks.append(dict(type='text',role='chapter',page=n,text=s))
                used.add(grid)
            else:blocks[-1]['text']+=' '+s
            last=None
            continue
        marked=bool(POINT.search(s))
        heading=(b>=68 and not marked or (n,y) in {(27,208),(84,73),(135,73),(201,150),(46,69)}
                 or n==15 and s.startswith('G मार्कर वाला गेट सिगनल-')) and len(s)>4
        fresh=not blocks or last is None
        if not fresh:
            pn,py,pr=last
            prev=blocks[-1]
            if (heading and prev.get('role')=='heading' and pn==n and
                y-py<28 and not prev['text'].endswith(('।',':','-')) and
                not re.match(r'\d+[.)]',s)):
                prev['text']+=' '+s
                last=(n,y,r)
                continue
            if (n,y)==(10,169):
                prev['text']+=' '+s
                last=(n,y,r)
                continue
            fresh=(n!=pn or prev.get('role') or marked or heading or b>=9 or
                   (pr<343 and not re.match(r'^[a-zA-Z]*\s*[:)]',s)) or
                   prev['text'].endswith(('।','?')) or y-py>27)
        if i==34 and n>=201 and not marked and s!='Abbreviations':
            fresh=False
        if fresh:
            block=dict(type='text',page=n,text=s)
            if heading:block['role']='heading'
            blocks.append(block)
        else:
            blocks[-1]['text']+=' '+s
        last=(n,y,r)
    assert used==set(index['figures'])
    assert {b['page'] for c in chapters for b in c['slices'][0]['blocks']}==set(range(1,204))
    for c in chapters:
        topic=c['slices'][0]
        head=next(b for b in topic['blocks'] if b['page']>3)
        if head.get('text') in [topic['title'],topic['titleHi']]:head['role']='chapter'
        # A printed line may start on a new page in the middle of a sentence.
        # Record the page anchor for review while keeping the sentence intact.
        out=[]
        for b in topic['blocks']:
            if (out and b['page']>out[-1]['page'] and b['page'] in {
                6,9,14,24,27,36,37,40,54,58,65,70,94,99,103,108,116,119,
                121,122,134,143,147,155,177,187,192,195}):
                assert not b.get('role') and b['type']==out[-1]['type']=='text'
                out[-1]['text']+=' '+b['text']
                out.append(dict(type='text',page=b['page'],role='chapter',text=b['text']))
            else:out.append(b)
        topic['blocks']=out
    # The opening chapter prints the definition terms in bold on the same
    # line as the prose. Promote the terms, not every short numbered item.
    terms=['पर्याप्त दूरी- (Adequate distance)','प्रस्थान प्राधिकार-Authority to proceed',
           'स्टेशन Station -','स्टेशन सीमा Station Limit -','ब्लॉक सेक्शन- Block Section',
           'स्टेशन सेक्शन- Station Section','ब्लॉक बैक- Block Back','ब्लॉक फ़ारवर्ड- Block Forward',
           '‘ड्राइवर ’Driver (लोको पायलट)','गार्ड Guard -','स्टेशन मास्टर- Station Master',
           'अंतर्पाशन Interlocking -','पृथक्करण Isolation -','मध्यवर्ती ब्लॉक पोस्ट Intermediate Block Post',
           'मध्यवर्ती ब्लॉक सिग्नल व्यवस्था Intermediate Block Signalling',
           'स्टेशनों का वर्गीकरण Classification of Stations -']
    for term in terms:
        k=next(i for i,b in enumerate(first['blocks']) if b['text'].startswith(term))
        b=first['blocks'][k]
        b['text']=b['text'][len(term):].strip()
        first['blocks'].insert(k,dict(type='text',page=b['page'],text=term.rstrip(' -').replace('-',' · '),role='heading'))
    # Keep the danda with its word when reflowing on narrow screens.
    for c in chapters:
        for block in c['slices'][0]['blocks']:
            if block['type']=='text' and block.get('role')!='chapter':
                block['text']=re.sub(r' +(?=।)', '', block['text']).replace(' ·  ', ' · ')
    book=dict(title='Traffic · Hindi Reference Notes',sourceName=src.name,sourceHash=EDITION,
              format='topics',locale='hi',pages=index['pages'],chapters=chapters)
    (ROOT/'book.json').write_text(json.dumps(book,ensure_ascii=False),encoding='utf8')
    print('Chapters',len(chapters),'figures',len(used),'blocks',sum(len(c['slices'][0]['blocks'])for c in chapters))

def inspect(doc):
    with (ROOT/'lines.txt').open('w',encoding='utf8') as f:
        for p in doc:
            for row in runs(p):print(p.number+1,*row,file=f)
if __name__ == '__main__':
    ROOT.mkdir(exist_ok=True,parents=True)
    src=Path(sys.argv[1])
    assert hashlib.sha256(src.read_bytes()).hexdigest()==EDITION
    pdf=fitz.open(src)
    inspect(pdf)
    if '--render' in sys.argv:render(pdf)
    compose(src)
