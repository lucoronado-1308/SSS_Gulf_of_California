import pandas as pd,numpy as np,matplotlib.pyplot as plt
from pathlib import Path
import sys
base=Path(sys.argv[1]) if len(sys.argv)>1 else Path('/mnt/data/r2work/new_processes'); out=Path(__file__).parent
# Seasonal maps on archived native grid; no interpolation of missing cells
x=pd.read_csv(base/'Salinidad_Golfo_2011_2021.csv'); x['date']=pd.to_datetime(x.Tiempo,format='%d-%b-%Y'); x['season']=x.date.dt.month.map({12:'Winter',1:'Winter',2:'Winter',3:'Spring',4:'Spring',5:'Spring',6:'Summer',7:'Summer',8:'Summer',9:'Autumn',10:'Autumn',11:'Autumn'})
fig,axs=plt.subplots(2,2,figsize=(8,9),layout='constrained'); levels=np.arange(33,36.51,.25)
for ax,s in zip(axs.flat,['Winter','Spring','Summer','Autumn']):
 z=x[x.season==s].pivot_table(index='Latitud',columns='Longitud',values='Salinidad',dropna=False); a=z.to_numpy(); im=ax.pcolormesh(z.columns,z.index,a,vmin=33,vmax=36.5,shading='nearest',cmap='viridis'); ax.contour(z.columns,z.index,a,levels=levels,colors='k',linewidths=.35,corner_mask=False); ax.set(title=s,xlabel='Longitude (°E)',ylabel='Latitude (°N)',aspect='equal')
fig.colorbar(im,ax=axs,label='Practical salinity',extend='both');fig.savefig(out/'R8_Figure6_reconstructed.png',dpi=350);plt.close(fig)
# count inset, standalone for insertion into existing map
fig,ax=plt.subplots(figsize=(6,3.5),layout='constrained'); a=np.arange(4);ax.bar(a-.18,[48,7,0,0],.36,label='Argo');ax.bar(a+.18,[0,99,79,0],.36,label='Campaigns');ax.set(xticks=a,xticklabels=['<22','22–<25','25–<28','28–32'],xlabel='Latitude (°N)',ylabel='Matched profiles');ax.legend();ax.text(.98,.75,'Buoy: 40 daily pairs\nat 25.77°N',transform=ax.transAxes,ha='right');fig.savefig(out/'R7_Figure1_inset.png',dpi=350);plt.close(fig)
# recompute descriptive metrics from recovered bins
b=pd.read_csv(out/'R3_new_bins.csv'); p=b.pivot(index='Latitude_center',columns='Source',values='Mean').dropna();d=p.WOA18-p['SMOS-BEC'];print(p, 'bias',d.mean(),'MAE',abs(d).mean(),'RMSE',np.sqrt((d*d).mean()),'r',p.WOA18.corr(p['SMOS-BEC']),'within',100*(abs(d)<=.3).mean());pd.DataFrame([dict(n=len(d),bias=d.mean(),MAE=abs(d).mean(),RMSE=np.sqrt((d*d).mean()),r=p.WOA18.corr(p['SMOS-BEC']),within=100*(abs(d)<=.3).mean())]).to_csv(out/'R3_recomputed_metrics.csv',index=False)
