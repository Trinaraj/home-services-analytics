"""Independent verification of bundled synthetic data; Python stdlib only."""
import csv, collections, datetime, pathlib, json
data = pathlib.Path(__file__).parent / "data"
def load(name):
    with (data / (name+".csv")).open(newline="", encoding="utf-8-sig") as f: return list(csv.DictReader(f))
b,c,p,ci,ca,r=[load(n) for n in ("bookings","customers","providers","cities","categories","customer_retention")]
def key(rows,field):
    out={x[field]:x for x in rows}
    assert len(out)==len(rows),f"Duplicate key: {field}"
    return out
customers=key(c,"customer_id"); providers=key(p,"provider_id"); cities=key(ci,"city_id"); categories=key(ca,"category_id")
key(b,"booking_id");retention=key(r,"customer_id")
for x in b:
    assert x["customer_id"] in customers and x["provider_id"] in providers and x["category_id"] in categories
for x in c: assert x["city_id"] in cities
for x in p: assert x["city_id"] in cities and x["category_id"] in categories
def day(s):return datetime.date.fromisoformat(s)
by_customer=collections.defaultdict(list)
for x in b:by_customer[x["customer_id"]].append(x)
recomputed={}
for cust,rows in by_customer.items():
    rows.sort(key=lambda x:(x["booked_on"],int(x["booking_id"])))
    first=rows[0]; start=day(first["service_date"])
    if start>datetime.date(2025,10,2):continue
    repeat=int(any(x["status"]=="Completed" and start<=day(x["service_date"])<=start+datetime.timedelta(days=90) for x in rows[1:]))
    outcome="Completed" if first["status"]=="Completed" else first["cancelled_by"]+" cancelled"
    recomputed[cust]=(customers[cust]["channel"],first["service_date"],outcome,repeat)
assert set(recomputed)==set(retention)
for cust,(channel,start,outcome,repeat) in recomputed.items():
    rr=retention[cust]
    assert (rr["channel"],rr["first_service_date"],rr["first_outcome"],int(rr["repeat_90d"]))==(channel,start,outcome,repeat),cust
completed=[x for x in b if x["status"]=="Completed"]
cancelled=[x for x in b if x["status"]=="Cancelled"]
net=lambda x:int(x["list_price"])-int(x["discount"])
ratings=[int(x["rating"]) for x in completed if x["rating"]]
n=len(b); e=len(r); rep=sum(int(x["repeat_90d"]) for x in r)
result={"Total Bookings":n,"Completed Bookings":len(completed),"Cancelled Bookings":len(cancelled),"Completion Rate":len(completed)/n,"Net Booking Value":sum(map(net,completed)),"Average Order Value":sum(map(net,completed))/len(completed),"Platform Fees":sum(net(x)*int(categories[x["category_id"]]["platform_fee_pct"])/100 for x in completed),"Average Rating":sum(ratings)/len(ratings),"Eligible Customers":e,"Repeat Customers":rep,"Non-repeat Customers":e-rep,"Repeat Rate":rep/e}
assert (n,len(completed),len(cancelled),e,rep)==(4870,4398,472,2019,832)
for name in ("channel","first_outcome","first_service_date"):
    g=collections.defaultdict(list)
    for x in r:g[x[name][:7] if name=="first_service_date" else x[name]].append(int(x["repeat_90d"]))
    result[name]={k:{"eligible":len(v),"repeat":sum(v),"rate":sum(v)/len(v)} for k,v in sorted(g.items())}
print(json.dumps(result,indent=2))
