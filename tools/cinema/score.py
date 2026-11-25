"""Original deterministic cinematic underscore for Contraluz (no sampled music)."""
import sys, wave
import numpy as np
RATE=48000
DURATION=30.0
rng=np.random.default_rng(114)
audio=np.zeros((int(RATE*DURATION),2),dtype=np.float64)
def add(signal,start,pan=0.0):
    first=int(start*RATE)
    n=min(len(signal),len(audio)-first)
    if n<=0:return
    audio[first:first+n,0]+=signal[:n]*np.sqrt((1-pan)*0.5)
    audio[first:first+n,1]+=signal[:n]*np.sqrt((1+pan)*0.5)
def note(hz,seconds,amp=0.1):
    t=np.arange(int(RATE*seconds))/RATE
    env=(1-np.exp(-t*18))*np.exp(-t*1.15)
    tone=np.sin(2*np.pi*hz*t)+0.28*np.sin(2*np.pi*hz*2.002*t)+0.08*np.sin(2*np.pi*hz*3*t)
    return tone*env*amp
# An intimate, slowly opening minor progression. Space remains for hands and ball.
for start,length,chord in [(0,7,[146.83,174.61,220]),(7,7,[116.54,146.83,174.61]),(14,7,[130.81,174.61,220]),(21,5,[130.81,164.81,196]),(26,4,[146.83,174.61,220])]:
    t=np.arange(int(RATE*(length+1.5)))/RATE
    env=np.minimum(t/1.6,1)*np.minimum(np.maximum(length+1.5-t,0)/2,1)
    for i,hz in enumerate(chord):
        pad=(np.sin(2*np.pi*hz*t+0.025*np.sin(t*1.7))+0.34*np.sin(2*np.pi*(hz*0.5)*t))
        add(pad*env*0.024,start,[-0.45,0.1,0.5][i])
for beat in np.arange(2.2,25.7,0.8):
    if beat<6.5 and int(beat*10)%16>5:continue
    t=np.arange(int(RATE*0.45))/RATE
    thump=np.sin(2*np.pi*(46*t+20*(1-np.exp(-t*22))/22))*np.exp(-t*14)
    add(thump*0.12,float(beat))
for i,start in enumerate([4.6,6.8,9.6,11.4,13.6,16.8,18.6,21.4,24.0]):
    add(note([293.66,349.23,440,523.25][i%4],2.8,0.055),start,(-1 if i%2 else 1)*0.25)
# Short reversed air textures support only major cuts, never loud swishes.
for start in [6.1,13.0,20.7,25.2]:
    n=int(RATE*0.65)
    noise=rng.normal(0,1,n)
    air=np.convolve(noise,np.ones(21)/21,mode='same')
    env=np.linspace(0,1,n)**2
    add(air*env*0.035,start,0.2)
for hz,start in [(293.66,26.05),(440,26.4),(587.33,26.75)]: add(note(hz,3,0.085),start)
# Small, natural stereo room tails; no brick-wall loudness.
for delay,gain in [(0.105,0.15),(0.21,0.10),(0.37,0.06)]:
    d=int(RATE*delay)
    audio[d:]+=audio[:-d,::-1].copy()*gain
fade=np.minimum(np.arange(len(audio))/RATE/0.6,1)*np.minimum(np.maximum(DURATION-np.arange(len(audio))/RATE,0)/1.1,1)
audio*=fade[:,None]
audio=np.tanh(audio*1.3)*0.70
with wave.open(sys.argv[1],'wb') as out:
    out.setnchannels(2);out.setsampwidth(2);out.setframerate(RATE)
    out.writeframes((np.clip(audio,-1,1)*32767).astype('<i2').tobytes())
print('CINEMA_SCORE_PASS',sys.argv[1])
