select
uta.utacd_cid as [Customer Number],
concat(left(mst.utacm_account,2),'-',substring(mst.utacm_account,3,8),'-',right(rtrim(mst.utacm_account),2)) as [Account Number],
cnm.fullname as [Customer Name],
arad.Line1 as [Billing Address],
arad.City as [Billing City],
arad.State as [Billing State],
arad.ZipCode as [Billing Zip],
mst.utacm_start_date as [Account Start Date],
concat(left(mst.utacm_account,2),'-',substring(mst.utacm_account,3,8),'-',right(rtrim(mst.utacm_account),2)) as [Service Location Number],
concat(mst.utacm_loc_no, ' ', mst.utacm_loc_street) as [Service Address],
mst.utacm_loc_city as [Service Address City],
mst.utacm_loc_state as [Service Address State],
mst.utacm_loc_zip as [Service Address Zip],
mtrm.SerialNumber as [Meter Number],
svm.utsvm_serv_seq as [Meter Position],
svm.utsvm_rate_code as [Bill Code],
mtrchng.utmtc_start_date as [Date Meter Installed],
mtrchng.utmtc_end_date as [Date Meter Removed],
mdt.utmtd_cnv_factor as [Meter Multiplier],
'' as [Latitude],
'' as [Longitude],
mst.utacm_stop_date as [Account End Date],
CASE WHEN LEFT(svm.utsvm_serv_code,1) = 'E' THEN 1 ELSE 2 END as [Service Type],
'' as [Payment Restriction],
arph.Number as [Primary Phone Number],
'' as [Customer Registration Code],
0.00 as [Total Balance Due],
0.00 as [Total Balance Past Due],
'' as [eBill Preference],
uta.utacd_start_date as [Account Service Location Start Date],
uta.utacd_stop_date as [Account Service Location End Date],
'' as [Meter Config],
'' as [Parent Meter],
'' as [eBill Configuration],
'' as [Unused],
mdt.utmtd_model as [Meter Model],
'' as [Square Foot],
'' as [Heat Type],
'' as [PIN],
mst.utacm_type as [Customer Class],
'' as [Billing History Messaging],
'' as [Tax Rate],
CASE WHEN svm.utsvm_serv_status = 'A' THEN 1 ELSE 0 end as [Account Status],
mtr.utsmt_remote_id as [Alternate Meter Number],
CONCAT(mst.utacm_loc_no,' ', 
     CASE WHEN CHARINDEX('#', mst.utacm_loc_street) > 0 THEN ltrim(rTRIM(LEFT(mst.utacm_loc_street, CHARINDEX('#', mst.utacm_loc_street) - 1))) ELSE ltrim(rTRIM(mst.utacm_loc_street)) END, 
	 ' ', ltrim(rtrim(mst.utacm_loc_zip))) as [Service Location Group],
svm.utsvm_cycle_code as [Bill Cycle ID],
'' as [Max Registrations],
'' as [Account Number Display],
'' as [Offset Meter Number],
'' as [Meter Config Start Date],
'' as [Secondary Account Number],
'' as [Service Type Description],
isnull(dp.deposit, 0.00) as [Deposit Amount],
'' as [Commercial],
'' as [Payment Plan Message],
'' as [Schedule Code]
from utactcid as uta
join utactmst mst on mst.utacm_account = uta.utacd_account
join utsvcmst svm on svm.utsvm_utacd_key = uta.utacd_key
join utsvcmtr mtr on mtr.utsmt_utsvm_key  = svm.utsvm_key
join utmtrdtl mdt on mdt.utmtd_key = mtr.utsmt_utmtd_key
join UtilityBilling.Meters mtrm on mtrm.Id = mdt.utmtd_utmtm_key
join AccountsReceivable.Customers arc on arc.Id = uta.utacd_cid
join AccountsReceivable.CustomerPrimaryData arpr on arpr.CustomerId = arc.Id
join AccountsReceivable.CustomerAddresses arad on arad.Id = arpr.CustomerDeliveryAddressId
left join AccountsReceivable.CustomerPhoneNumbers arph on arph.Id = arpr.CustomerPhoneNumberId
left join AccountsReceivable.CustomerEmailAddresses arem on arem.Id = arpr.CustomerEmailAddressId
outer apply (select top 1 arcn.[Full] as fullname
from AccountsReceivable.CustomerDeliveryAddresses da 
join AccountsReceivable.CustomerNames arcn on arcn.Id = da.CustomerName1Id
where da.CustomerId = arc.Id order by da.Sequence asc) as cnm 
outer apply (select sum(dep.utcdp_deposit) deposit from utactcdp dep where dep.utcdp_utacd_key = uta.utacd_utacm_key and dep.utcdp_serv_code = svm.utsvm_serv_code group by dep.utcdp_utacd_key ) as dp
outer apply (select top 1 mtrch.utmtc_start_date, mtrch.utmtc_end_date from utmtrchg mtrch 
      where mtrch.utmtc_utmtm_key = mtrm.Id and mtrch.utmtc_serv_seq = svm.utsvm_serv_seq 
	  order by mtrch.utmtc_start_date desc) as mtrchng
where svm.utsvm_serv_type = 'M' and uta.utacd_stop_date > '2023-01-01'
order by uta.utacd_cid
