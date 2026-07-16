# Power BI, Explained Like You're a Kid: The Candy Kingdom Store

Imagine you own a pretend candy shop chain called **Candy Kingdom**. You have
six stores, twenty kinds of candy and toys, fifty customers, and a whole
year of receipts. Right now all of that is just boring lists of numbers in
files. Power BI's whole job is to take those boring lists and turn them into
pictures that tell you a story — like "ice cream sells way more in July" or
"our best customers live in Meadowbrook."

Think of Power BI like a kitchen:
- **Get Data** = bringing groceries (your files) into the kitchen
- **Power Query** = washing and chopping the ingredients (cleaning the data)
- **Data Model / Relationships** = arranging ingredients so they work
  together (connecting your tables)
- **DAX measures** = recipes (formulas that calculate things, like "total
  candy sold")
- **Visuals** = plating the food so it looks good (charts and dashboards)

We'll do all five steps, in order. Don't skip steps — each one needs the
one before it.

---

## Step 0: Meet your data

Everything lives in `data/`. Five files, five tables:

| File | What it is | Think of it as |
|---|---|---|
| `Sales.csv` | Every single item ever sold (1,600+ rows) | The pile of every receipt |
| `Products.csv` | The 20 things Candy Kingdom sells | The menu board |
| `Customers.csv` | The 50 people who shop there | The customer list |
| `Stores.csv` | The 6 shop locations | The map of shops |
| `Calendar.csv` | Every day of the year 2025 | A calendar on the wall |

`Sales.csv` is special. It's called a **fact table** — it just records
*what happened* (one candy, sold to one customer, at one store, on one day).
It doesn't say the customer's name or the product's price — it only has
**ID numbers** that point to the other tables, like a claim ticket that
points to the real details.

The other four files are called **dimension tables** — they hold the
descriptive details. This pattern (one big pile of events pointing out to
smaller detail tables) is called a **star schema**, because if you draw it,
the fact table sits in the middle with the dimension tables around it like
points of a star. Almost every real Power BI report is built this way, so
getting comfortable with it here will pay off everywhere else.

---

## Step 1: Get Data (bring the groceries into the kitchen)

1. Open **Power BI Desktop**.
2. On the Home ribbon, click **Get Data → Text/CSV**.
3. Navigate to the `powerbi-learning-project/data/` folder.
4. Import **Sales.csv** first, click **Transform Data** (not "Load" yet —
   we want to peek and clean first).
5. Repeat **Get Data → Text/CSV** for **Products.csv**, **Customers.csv**,
   **Stores.csv**, and **Calendar.csv**, each time choosing **Transform
   Data** so they all land in the Power Query Editor together.

You should now see all 5 tables listed on the left side of the **Power
Query Editor** window. That window is our kitchen counter — nothing is
"in" the report yet, we're just prepping.

---

## Step 2: Power Query (wash and chop the ingredients)

Real data is never perfectly clean, so we've hidden a few tiny messes in
here on purpose — just like real life. Let's fix them one at a time.

### 2a. Fix the Customers table
Click on the **Customers** table on the left.

- Look at the **Gender** column. Some values are `Female`/`Male`, but a few
  sneaky ones are lowercase `female`. Select the column, go to the
  **Transform** tab → **Format → Capitalize Each Word**. Now everything
  matches. (Why this matters: Power BI would otherwise count "Female" and
  "female" as two *different* groups, which would make your charts wrong.)
- Look at the **City** column. Some values have extra spaces, like
  `"  Lakeside "`. Select the column → **Transform** tab → **Format →
  Trim**. This snips off the invisible spaces at the edges.

### 2b. Fix the Sales table
Click on the **Sales** table.

- Look at the **Discount** column. A few rows are blank — those orders
  really did have a $0 discount, the number just didn't get recorded. Right
  click the column header → **Replace Values** → replace blank (leave
  "Value To Find" empty) with `0`.
- Check the column's data type icon in the header. Make sure **Discount**
  and **Quantity** show as a number type (icon looks like `1.2` or `123`),
  and **OrderDate** shows as a **Date** type (calendar icon). If any are
  wrong, click the icon and pick the correct type. Getting types right now
  saves you from weird chart behavior later.

### 2c. Quick check on the rest
Click through **Products**, **Stores**, and **Calendar** and just confirm
each column's data type makes sense (IDs and prices as numbers, dates as
dates, names as text). Nothing else needs fixing there.

### 2d. Load it in
Click **Close & Apply** (top-left of the Power Query Editor ribbon). Your
five clean tables now load into the actual Power BI report.

---

## Step 3: Build the Data Model (arrange the ingredients so they connect)

Click the **Model view** icon on the left sidebar (it looks like three
connected boxes). You'll see your 5 tables floating around, not connected
yet — like ingredients sitting in separate bowls.

We need to draw the connections (called **relationships**) from the fact
table (`Sales`) out to each dimension table, matching the ID columns:

1. Drag from `Sales[ProductID]` to `Products[ProductID]`.
2. Drag from `Sales[CustomerID]` to `Customers[CustomerID]`.
3. Drag from `Sales[StoreID]` to `Stores[StoreID]`.
4. Drag from `Sales[OrderDate]` to `Calendar[Date]`.

After each drag, a line appears between the tables. When you release, Power
BI usually auto-detects it should be a **one-to-many** relationship (one
product can appear on *many* sales rows, but each sales row has only *one*
product). If a dialog pops up, confirm the direction shows the "1" on the
dimension table side and the "many" (`*`) on the `Sales` side.

Now step back and look: you should see `Sales` in the middle with four
lines fanning out to `Products`, `Customers`, `Stores`, and `Calendar` —
that's your star shape from Step 0, now actually built.

**Why this matters:** relationships are what let Power BI answer questions
like *"show me sales, broken down by product category"* even though
`Sales` doesn't contain the word "category" anywhere — it borrows that
detail by following the line over to `Products`.

---

## Step 4: DAX Measures (write your recipes)

DAX is the formula language of Power BI. A **measure** is a saved
calculation you can reuse in any chart. Let's write a few starter recipes.

Go to **Report view**, click on the `Sales` table in the field list on the
right, then click **New Measure** on the ribbon (Table Tools / Modeling
tab). Type each formula below, pressing Enter after each one.

```DAX
Total Quantity Sold = SUM(Sales[Quantity])
```
*In plain English: add up every "Quantity" number in the Sales table.*

```DAX
Total Revenue = SUMX(
    Sales,
    Sales[Quantity] * RELATED(Products[UnitPrice]) * (1 - Sales[Discount])
)
```
*In plain English: for every single sale, multiply how many were bought by
the price, then subtract the discount — and add all of those up. `RELATED`
is the magic word that reaches across the line we drew in Step 3 to grab
the price from the Products table.*

```DAX
Total Cost = SUMX(
    Sales,
    Sales[Quantity] * RELATED(Products[UnitCost])
)
```

```DAX
Total Profit = [Total Revenue] - [Total Cost]
```
*This one reuses the two measures you already made, like a recipe that
calls two smaller recipes.*

```DAX
Average Order Value = DIVIDE([Total Revenue], DISTINCTCOUNT(Sales[SalesID]))
```
*`DIVIDE` is a safer way to divide in DAX — if there were ever zero orders,
it returns blank instead of crashing with a divide-by-zero error.*

You now have 5 measures sitting in your `Sales` table in the field list,
ready to drop into any chart.

---

## Step 5: Visualizations (plate the food)

Now the fun part. On a blank report page, build these one at a time. For
each one: click an empty part of the canvas first, then click the visual
icon in the **Visualizations** pane, then drag fields onto it.

1. **Card** — drag `Total Revenue` onto it. This is your simplest visual:
   one big number. Add two more cards for `Total Profit` and `Total
   Quantity Sold`. These become the "headline numbers" at the top of your
   report.

2. **Line chart** — X-axis: `Calendar[MonthName]`. Values: `Total Revenue`.
   You should see revenue rise in summer (ice cream!) and again in October
   and December (Halloween candy, holiday toys). This shows a trend over
   time.

3. **Bar chart (Clustered Column)** — Axis: `Products[Category]`. Values:
   `Total Revenue`. This ranks your product categories from best to worst
   seller — instantly obvious which candy category makes the most money.

4. **Bar chart** — Axis: `Stores[StoreName]`. Values: `Total Profit`. Now
   you can see which shop location is the most profitable.

5. **Pie or Donut chart** — Legend: `Customers[AgeGroup]`. Values: `Total
   Quantity Sold`. Shows which age group buys the most items.

6. **Table** — Columns: `Products[ProductName]`, `Total Quantity Sold`,
   `Total Revenue`, `Total Profit`. Sort by `Total Profit` descending
   (click the column header). This is your "best sellers list."

7. **Slicer** — drag `Calendar[MonthName]` into a slicer visual, and place
   it at the top of the page. A slicer is a filter button you click right
   on the report — try clicking different months and watch every other
   visual on the page update at once. That's the real magic of Power BI:
   everything is connected through the relationships you built in Step 3.

8. **Map visual** — Location: `Stores[City]`. Size: `Total Revenue`. Shows
   your shops on an actual map, sized by how much money they make.

Arrange the cards along the top, the line chart and category bar chart in
the middle, and the table and map below. Give the page a title text box:
"Candy Kingdom — Year in Review."

---

## Step 6: What you just learned (and where to go next)

You practiced the full Power BI pipeline that every real business report
uses:

1. **Get Data** — importing files
2. **Power Query** — cleaning messy real-world data (blanks, spacing,
   inconsistent casing, data types)
3. **Data Modeling** — connecting a fact table to dimension tables in a
   star schema
4. **DAX** — writing measures, including one measure that calls another
5. **Visualizations** — cards, line charts, bar charts, pie charts, a
   table, a slicer, and a map, all filtering each other automatically

### Ideas to practice further, on your own
- Add a measure for **Discount Given** = `SUMX(Sales, Sales[Quantity] * RELATED(Products[UnitPrice]) * Sales[Discount])`.
- Add a **Profit Margin %** measure using `DIVIDE([Total Profit], [Total Revenue])` and format it as a percentage.
- Try a **matrix visual** with `Region` on rows and `Category` on columns, values `Total Revenue` — a mini pivot table.
- Add a second report page called "Customer Insights" using the `Customers` table (Gender, AgeGroup, MembershipType) as filters.
- Try `Calendar[Quarter]` instead of `MonthName` on the line chart and compare the shape of the trend.
- Right-click any visual → **Sort by** to change ranking order, and try renaming visual titles to be more descriptive.

There's no wrong way to explore from here — the data and the relationships
are solid, so anything you build on top of them will work.
