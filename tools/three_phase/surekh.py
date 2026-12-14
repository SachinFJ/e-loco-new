"""Decode the embedded DVBTTSurekhEN subsets in the Central Railway manual.
Letter codes differ between normal and bold faces. Preserve Latin equipment labels.
"""
import pymupdf as fitz
import re
import unicodedata

HALVES = dict(zip('fghsतt\x81¡¢£¬\xad®¯°²³´µ»¾¿ÀÁÂÃ•“—‘–d',
                   ['ख','ग','ण','ख','त','ग','ण','त्र','त्त','थ','ध','न','न्न','प','फ','ब','भ','म','य','ल','व','श','श','श्र','ष','स','ज','च','झ','घ','ज्ञ','क्ष']))
HALVES['Ÿ']='त'
FULL = {'Œ':'क्','œ':'ढ','Š':'ऋ','š':'ठ','ˆ':'उ','”':'छ','†':'अ','‡':'इ','…':'।','‰':'ऊ','‹':'ए','›':'ड','™':'ट',
        '¤':'द','¥':'दृ','¦':'द्र','§':'द्द','¨':'द्ध','ª':'द्य','«':'द्व','±':'फ','¶':'्य','¸':'र','¹':'रु','º':'रू','¼':'ट्ट','Æ':'ह','ô':'ळ',
        'Í':'़','Î':'्र','Ï':'्र','Ð':'्र','Ñ':'ँ','Ò':'्र','Ó':'ं','Ô':'@','Õ':'@ं','Ö':'ा',
        '×':'#','Ø':'#ं','Ù':'#@','Ú':'#@ं','Û':'#','Ü':'#ं','ß':'ी','à':'ीं','á':'ी@','ã':'ु','ä':'्रु','æ':'ू',
        'é':'ृ','ê':'े','ë':'ें','ì':'े@','í':'े@ं','î':'ै','ï':'ैं','ò':'ॉ','ö':'','Ì':''}
BASE=r'[क-ह](?:़)?(?:्[क-ह]़?)*'

def token(word, bold):
    if all(ord(l)<128 or l in '’' for l in word) or re.match(r'‘[a-zA-Z0-9]',word): return word
    word=word.replace('eúdÖ','कक्ष').replace('‘Ö','घ').replace('’','').replace('‡Ô','ई').replace('‡Õ','ईं').replace('Ãö','ÃÖ').replace('ÑÓ','Ñ').replace('ëê','ë')
    word=re.sub(r'[úûüýþ]', '', word)
    result=''
    for i,ch in enumerate(word):
        after=word[i+1:i+2]
        if ch in 'eq' and (after and ord(after)>127 or len(word)==1 or i and ord(word[i-1])>127):
            result += ('क्ष्' if after=='Ö' else 'क्ष') if ch=='e' and bold else 'क'
        elif ch in HALVES and (ord(ch)>127 or (after and ord(after)>127) or (i and ord(word[i-1])>127)):
            result+=HALVES[ch]+'्'
        else: result+=FULL.get(ch,ch)
    result=result.replace('्ा','').replace('््','्').replace('ाे','ो').replace('ाै','ौ').replace('ाॉ','ॉ')
    for key,val in [('अॉ','ऑ'),('अो','ओ'),('अौ','औ'),('अा','आ'),('एे','ऐ'),('इ@','ई')]:
        result=result.replace(key,val)
    result=re.sub(r'#(@?)(ं?)('+BASE+')',lambda x:('र्' if x[1] else '')+x[3]+'ि'+x[2],result)
    result=re.sub('('+BASE+'[ा-ौँं]*)@',r'र्\1',result)
    result=result.replace('मंुंबई','मुंबई').replace('कांटेÈटस[','कांटेक्टर्स').replace('काय[रत्','कार्यरत्').replace('400 001 प्','400 001').replace('ट्रेन क्षन्','ट्रेन कन्').replace('q.च.','क.च.')
    return unicodedata.normalize('NFC',re.sub(r'([ा-ौँं])\1',r'\1',result))

def decode(line,bold=False):
    return ' '.join(token(w,bold) for w in line.split())

def lines(page):
    result=[]
    for block in page.get_text("dict",flags=fitz.TEXTFLAGS_DICT & ~fitz.TEXT_PRESERVE_IMAGES)['blocks']:
        for line in block['lines']:
            spans=line['spans']
            x,y,right,bottom=line['bbox']
            if y>=page.rect.height-75 and any('Mangal' in s['font'] for s in spans):continue
            if y>=page.rect.height-45 and re.fullmatch(r'[\s\d]*',''.join(s['text'] for s in spans)):continue
            raw=''.join(s['text'] for s in spans)
            if not raw.strip():continue
            major=max(spans,key=lambda s:len(s['text'].strip()))
            bold='Bold' in major['font']
            text=decode(raw,bold) if any('Surekh' in s['font'] for s in spans) else ' '.join(raw.replace('\uf0b7','•').replace('\uf0b1','±').split())
            text=text.replace('\uf0b7','•').replace('\uf0b1','±').replace("400 001 प्","400 001").replace('ट्रेन क्षन्','ट्रेन कन्')
            if text:result.append((x,y,right,bottom,text,bold,major['size']))
    return result
