-- Review sample only: no older-adjustment replay yet; not for daily scheduling.
DECLARE @BillDateFrom date = '2026-06-01'; -- Explicit sample window; set before running.
select
concat(left(mst.utacm_account,2),'-',substring(mst.utacm_account,3,8),'-',right(rtrim(mst.utacm_account),2)) as [Account Number],
bsvm.utbmt_act_read_p as [Previous Meter Reading],
bsvm.utbmt_act_read as [Present Meter Reading],
bsvm.utbmt_billed_usage as [Usage],
convert(varchar, bh.utblh_bill_date, 101) as [Bill Date Date],
convert(varchar, bsv.utbls_from_date, 101) as [Bill From Date Date],
convert(varchar, bsv.utbls_to_date, 101) as [Bill To Date Date],
mtrm.SerialNumber as [Meter Number],
bsv.utbls_rate_cd_cur as [Bill Code],
bsv.utbls_base_amt + bsv.utbls_cons_amt as [Bill Amount Due],
bsv.utbls_base_amt as [Base Amount],
bsv.utbls_cons_amt as [Consumption Amount],
convert(varchar,bh.utblh_bill_date, 101) as [Bill Due Date],
bh.utblh_key as [Invoice Number],
bsv.utbls_base_amt + bsv.utbls_cons_amt as [Billed Current],
uta.utacd_cid as [Customer Number],
'' as [Rate Cost Code]
from utactcid as uta
join utactmst mst on mst.utacm_account = uta.utacd_account
join utbilhdr bh on bh.utblh_utacd_key = uta.utacd_key
join utbilsvc bsv on bsv.utbls_utblh_key = bh.utblh_key
left join utbilmtr bsvm on bsvm.utbmt_utbls_key = bsv.utbls_key
left join utmtrdtl mdt on mdt.utmtd_key = bsvm.utbmt_utmtd_key
left join UtilityBilling.Meters mtrm on mtrm.Id = mdt.utmtd_utmtm_key
where bh.utblh_bill_date >= @BillDateFrom  and bsv.utbls_serv_type = 'M'
