Place the SAP Crystal Reports for Visual Studio 64-bit runtime MSI here and rename it:

    CRRuntime_64bit.msi

The runtime redistributable must match the Crystal Reports version used to design/build the reports.
Do not commit the MSI to source control; obtain it from SAP and confirm its redistribution terms.

The Windows container also requires Microsoft OLE DB Driver 18 for SQL Server as:

    msoledbsql18.msi

The report uses the `MSOLEDBSQL` provider name supplied by Driver 18. Installer
binaries are intentionally ignored by Git.
