from tables import fine, coarse

def table_text(name, table):
    rows = []
    for a in range(0, 256, 8):
        rows.append("        " + ", ".join(str(v) for v in table[a : a + 8]))
    return "    constant " + name + " : table_t := (\n" + ",\n".join(rows) + "\n    );\n"

with open("relay_tables.vhd", "w") as f:
    f.write("-- Written by write_tables.py. Do not edit by hand.\n")
    f.write("package relay_tables is\n")
    f.write("    type table_t is array (0 to 255) of natural range 0 to 32767;\n\n")
    f.write(table_text("FINE", fine) + "\n")
    f.write(table_text("COARSE", coarse))
    f.write("end package;\n")

print("Fine:  ", len(fine), "entries, first", fine[0], "last", fine[-1])
print("Coarse:", len(coarse), "entries, first used", coarse[32], "last", coarse[-1])