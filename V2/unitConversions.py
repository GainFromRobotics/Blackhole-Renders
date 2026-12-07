# Exists so I can convert some constants from one unit to another with high precision
# https://pythonknowledgebuilding.com/how-to-perform-calculations-requiring-high-numerical-precision/
from decimal import Decimal, getcontext

ctx = getcontext()
ctx.prec = 24

# Start with some basic constants
c_MpS = Decimal('299792458') # https://en.wikipedia.org/wiki/Speed_of_light
G_MMMpKGSS = Decimal('6.6743015e-11') # https://en.wikipedia.org/wiki/Gravitational_constant

# Set some conversions
MpAU = Decimal('149597870770') # https://en.wikipedia.org/wiki/Astronomical_unit
KGpM0 = Decimal('1.988416e30') # https://en.wikipedia.org/wiki/Solar_mass
MpKM = Decimal(1000)

# Get Speed of light in AUpS
c_AUpS = c_MpS / MpAU
#print(c_AUpS)

# Get gravitational constant in (AU)(AU)(AU)p(M0)(S)(S)
G_AUAUAUpMoSS = G_MMMpKGSS * KGpM0 / (MpAU * MpAU * MpAU)
#print(G_AUAUAUpMoSS)

# Get speed of light in KMpS
C_KMpS = c_MpS / MpKM
print(C_KMpS)

# Get Gravitational constant in KM^3/M0S^2
G_KMKMKMpM0SS = G_MMMpKGSS * KGpM0 / (MpKM * MpKM * MpKM)
print(G_KMKMKMpM0SS)

