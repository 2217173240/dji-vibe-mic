from pathlib import Path
import re,sys
def pdf(i):return next(Path("txt").glob('*'+str(i)+'.txt')).read_text().split('\f')
def clean(s):return ' '.join(s.split())
def lines(i,n):return [clean(x) for x in pdf(i)[n-1].splitlines()if x.strip()]
