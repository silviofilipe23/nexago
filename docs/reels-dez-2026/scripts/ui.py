#!/usr/bin/env python3
import json,subprocess,sys,os
dev=os.environ.get('DEV','9C2E946A-77D2-4337-97C3-92E4926B5495')
raw=subprocess.run(['maestro','--device',dev,'hierarchy'],capture_output=True,text=True).stdout
raw=raw[raw.find('{'):]
d=json.loads(raw)
def walk(n):
    a=n.get('attributes',{})
    t=(a.get('accessibilityText') or a.get('text') or '').strip().replace('\n',' | ')
    if t: print(t[:80], a.get('bounds'))
    for c in n.get('children',[]): walk(c)
walk(d)
