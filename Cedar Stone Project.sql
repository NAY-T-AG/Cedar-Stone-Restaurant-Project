---- Revenue ----

select DATENAME(MONTH,Date) as Month, sum(Card_Sales_Till_GBP + Card_Machine_Report_GBP + Cash_Sales_GBP +
Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + Just_Eat_Sales_GBP) as Revenue
from cedar.dbo.daily_sales group by DATENAME(MONTH,Date), month(date) order by month(date) asc


---- Gross Profit ----

with NetRevenue as (select DATENAME(MONTH,Date) as Month, sum(Card_Sales_Till_GBP + Card_Machine_Report_GBP + Cash_Sales_GBP +
Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + Just_Eat_Sales_GBP) as Revenue
from cedar.dbo.daily_sales group by DATENAME(MONTH,Date))
,

COGS as (select datename(month,Invoice_Date) as Month,sum(Quantity*Unit_Cost_GBP) as Purchase 
from cedar.dbo.purchasing_log group by datename(month,Invoice_Date))


select A.Month,(A.Revenue - B.Purchase) as [Gross Profit] from NetRevenue A
inner join COGS B
on A.Month = B.Month

---- Net Profit ----

with NetRevenue as (select DATENAME(MONTH,Date) as Month, sum(Card_Sales_Till_GBP + Card_Machine_Report_GBP + Cash_Sales_GBP +
Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + Just_Eat_Sales_GBP) as Revenue
from cedar.dbo.daily_sales group by DATENAME(MONTH,Date))
,

COGS as (select datename(month,Invoice_Date) as Month,sum(Quantity * Unit_Cost_GBP) as Purchase 
from cedar.dbo.purchasing_log group by datename(month,Invoice_Date))

,

Labour as (select datename(month,A.Date) as Month, sum(A.Paid_Hours * B.Hourly_Rate) as LabourHr from cedar.dbo.rota_detail A
			inner join cedar.dbo.staff B
			on A.Staff_ID = B.Staff_ID group by datename(month,A.Date))

,


Expenses as (select datename(month, isnull(A.Date,B.Invoice_Date)) as Month, 
			sum(isnull(A.Cash_Expenses_GBP,0) + isnull(B.Net_Amount_GBP,0)) as [Total Expenses]
			from cedar.dbo.daily_sales A
			full join cedar.dbo.external_expenses B
			on A.Date = B.Invoice_Date group by datename(month, isnull(A.Date,B.Invoice_Date)))

select A.Month,Round(((A.Revenue - B.Purchase - D.[Total Expenses]) * 0.8 ) - C.LabourHr, 2) as [Net Profit] 
from NetRevenue A
inner join COGS B
on A.Month = B.Month
inner Join Labour C
On A.Month = C.Month
inner join Expenses D
On A.Month = D.Month


---- Total Supplies Expense ----

select Item_or_Description, sum(Quantity) as TotalQty, sum(Quantity * Unit_Cost_GBP) as TotalCost
from cedar.dbo.purchasing_log group by Item_or_Description


---- Labor Cost Percentage, Prime Cost Percentage, Net Profit Margin ----

With Revenue as (select datename(month,A.date) as Month, MONTH(A.date) as monthno,
round (sum(A.Card_Machine_Report_GBP + A.Cash_Sales_GBP + A.Deliveroo_Sales_GBP + A.Uber_Eats_Sales_GBP + 
A.Just_Eat_Sales_GBP),2) as [Total Sales] from cedar.dbo.daily_sales A
group by datename(month,A.date), MONTH(A.date))

,

LabourCost as (select datename(month,A.date) as Month,
round(sum(A.Paid_Hours * B.Hourly_Rate),2) as [Total Labour Hr]
from cedar.dbo.rota_detail A
full join cedar.dbo.staff B
On A.Staff_ID = B.Staff_ID
group by datename(month,A.date))

,

COGS as (select datename(month,Invoice_Date) as Month, round (sum(Quantity * Unit_Cost_GBP),2) as [Total Food Cost] 
from cedar.dbo.purchasing_log group by datename(month,Invoice_Date))

,

AdditionalExpenses as (select d1 as Month, t1+t2 as [Total Expenses]from
(select DATENAME(MONTH,Date) as d1, sum(Cash_Expenses_GBP) as t1
from cedar.dbo.daily_sales group by DATENAME(MONTH,Date))A
INNER Join (select DATENAME(MONTH,Invoice_Date) as d2, 
sum(Net_Amount_GBP) as t2 from cedar.dbo.external_expenses group by DATENAME(MONTH,Invoice_Date)) B
On A.d1 = B.d2)

select A.Month, concat(round((B.[Total Labour Hr] / A.[Total Sales]) * 100,2),'%') as [Labour Cost %],
concat(round((B.[Total Labour Hr]+C.[Total Food Cost]) / A.[Total Sales] * 100,2),'%') as [Prime Cost %],
concat(round(((A.[Total Sales]-B.[Total Labour Hr]-C.[Total Food Cost]-D.[Total Expenses]) / A.[Total Sales] * 80),2),'%')
as [Net Profit Margin]
from Revenue A
left join LabourCost B
on A.Month = B.Month
left join COGS C
on A.Month = C.Month
left Join AdditionalExpenses D
On A.Month = D.Month
order by A.monthno


---- Sales by Channel ----

select datename(month,date) as Month,
sum(Card_Machine_Report_GBP + Cash_Sales_GBP) as [Dine In], sum(Deliveroo_Sales_GBP) as Deliveroo,
sum(Uber_Eats_Sales_GBP) as [Uber Eats],
sum(Just_Eat_Sales_GBP) as [Just Eat] from cedar.dbo.daily_sales group by datename(month,date)


---- Sales by Day (For Promotional Purposes) ----

select Month, [Monday],[Tuesday],[Wednesday],[Thursday],[Friday],[Saturday],[Sunday] from
(select datename(month,date) as Month, Month(date) as Monthno, Day, 
sum(Card_Machine_Report_GBP + Cash_Sales_GBP + Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + Just_Eat_Sales_GBP)as Total
from cedar.dbo.daily_sales group by datename(month,date) ,Month(date), Day) as SourceTable
Pivot
(Sum(Total) for Day in ([Monday],[Tuesday],[Wednesday],[Thursday],[Friday],[Saturday],[Sunday])
) as pivottable
order by Monthno


---- Pepole exceeding allowed working hour ----

With Rota as (select datename(month,A.Date) as Month,Month(A.date) as monthno, A.Day,
A.Staff_ID,B.Staff_Name, B.Team, B.Hourly_Rate,Sum(A.Paid_Hours) as TotalHR 
from cedar.dbo.rota_detail A 
left join cedar.dbo.staff B
on A.Staff_ID = B.Staff_ID
where A.Day in ('Friday', 'Saturday')
group by datename(month,A.Date),Month(A.date),A.Staff_ID,B.Staff_Name, B.Team,B.Hourly_Rate, A.Day)

,

ranked as (select Month, Day, Staff_ID, Staff_Name, Team, Hourly_Rate, TotalHr, monthno,
Dense_Rank() Over(partition by Month, Day, Team order by TotalHR desc) Rankno  from rota)

select Month, Day, Staff_ID, Staff_Name, Team, TotalHr, Hourly_Rate,
case when Hourly_Rate >= '13'
Then '90'
Else '100' End as Bonus
from ranked where Rankno = 1
order by monthno, Day, Staff_ID, Team


---- Sales Per Labour Hour ----

With Revenue as (select datename(month,A.date) as Month, MONTH(A.date) as monthno,
round (sum(A.Card_Machine_Report_GBP + A.Cash_Sales_GBP + A.Deliveroo_Sales_GBP + A.Uber_Eats_Sales_GBP + 
A.Just_Eat_Sales_GBP),2) as [Total Sales] from cedar.dbo.daily_sales A
group by datename(month,A.date), MONTH(A.date))

,

LabourHr as (select datename(month,A.date) as Month,
sum(A.Paid_Hours) as [Total Labour Hr]
from cedar.dbo.rota_detail A
full join cedar.dbo.staff B
On A.Staff_ID = B.Staff_ID
group by datename(month,A.date))


select A.Month, round(([Total Sales] / [Total Labour Hr]),2) as [Sales Per Labour Hr]
from Revenue A
Left Join LabourHr B
On A.Month = B.Month


---- Dine In and Delivery Comparison ----

With DineIn as (select datename(month,date) as Month, 'Dine In' as Channel,
sum(Card_Machine_Report_GBP + Cash_Sales_GBP) as Total,
concat(round(sum(Card_Machine_Report_GBP + Cash_Sales_GBP) /
sum(Card_Machine_Report_GBP + Cash_Sales_GBP + Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + 
Just_Eat_Sales_GBP) * 100,2), '%') as [Percentage]
from cedar.dbo.daily_sales 
group by datename(month,date))

,

Delivery as (select datename(month,date) as Month, 'Delivery' as Channel,
sum(Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP +
Just_Eat_Sales_GBP) as Total, 
concat(round(sum(Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + Just_Eat_Sales_GBP) /
sum(Card_Machine_Report_GBP + Cash_Sales_GBP + Deliveroo_Sales_GBP + Uber_Eats_Sales_GBP + 
Just_Eat_Sales_GBP) * 100,2), '%') as [Percentage]
from cedar.dbo.daily_sales group by datename(month,date))

select * from dinein
union all
select * from delivery
