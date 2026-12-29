# Wide World Importers | Sales and Delivery Analytics

This project uses Microsoft’s [Wide World Importers](https://github.com/microsoft/sql-server-samples/releases/tag/wide-world-importers-v1.0) sample database to explore two questions for a fictional wholesaler.

- Which products and customers generate the most sales and the highest profit margins?
- Which deliveries arrived late, and which invoices are still awaiting delivery confirmation?

## Planned workflow

1. Load six transactional tables into PostgreSQL on Neon and simulate new orders and delivery updates.
2. Use Python and SQL to validate changes and build a reporting model. Count each invoice once for delivery metrics, even when it contains multiple sales lines.
3. Schedule the pipeline with GitHub Actions and refresh a Power BI report with two pages, **Sales & Margin** and **Delivery Performance**.

## Status

In development.
