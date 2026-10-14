xtrax -t billings -f e:\tcg\exports\AspenCo_MyMeter_Billing_History_Export.csv -sql sql_aspen.json
xtrax -t customers -f e:\tcg\exports\AspenCo_MyMeter_Customer_Export.csv -sql sql_aspen.json
xtrax -t customers -f e:\tcg\exports\AspenCo_MyMeter_Customer_Export.csv -sql sql_aspen.json -ftp sftp_aspen.json
xtrax -t billings -f e:\tcg\exports\AspenCo_MyMeter_Billing_History_Export.csv -sql sql_aspen.json -ftp sftp_aspen.json
