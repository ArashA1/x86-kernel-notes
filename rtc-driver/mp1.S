#  mp1.S - missile-command version

.data
    
    #  Constants for accessing the fields of a struct missile, 
    #  struct missile is defined in rtc.h and mp1.h

    NEXT 	  = 0
    X	  	  = 4
    Y	  	  = 8
    VX	      = 12
    VY	      = 16
    DEST_X	  = 20
    DEST_Y	  = 24
    EXPLODED  = 28
    C	      = 32

    #  Character to draw for an explosion - '@'

    EXPLOSION = 64 # EXPLOSION CHARACTER
    SPACEC = 32 # ascii space
    MAXX = 79 # max for x 
    MAXY = 24 # max for y
    SCREENVAL = 160 # 80 * 2 for screen adjust
    SHIFTA = 16 # shift by 16
    DOUBL = 2 # doubling or adding by 2
    STARTX = 40 # start x coord
    STARTY = 12 # start y coord
    XHAIRV = 43 # ascii for +
    LOOPC = 5 # loop for printing bases
    SIZER = 33 # size of struct
    XCONE = 18 # base coord for base 1
    XCTWO = 38 # base coord for base 2
    XCTHREE = 58 # base coord for base 3

#  Data shared between this file and rtc.c helper functions

#  This '.globl' directive makes these symbols visible externally
.globl mp1_missile_list, base_alive, mp1_score

mp1_missile_list:	.long 0x0	#  Head of list pointer
base_alive:		    .long 0x0	#  Array of 3 bytes, plus a padding byte
mp1_score:		    .long 0x0	#  Player's current score


#  Data private to this  file

base_pic:     	    .string "/^^^\\"	#  Picture of a live base
dead_base_pic: 	    .string "xxxxx"	#  Picture of a dead base
crosshairs_x:		.long 0x0	#  X-position of the crosshairs
crosshairs_y:		.long 0x0	#  Y-position of the crosshairs

.text

#  void mp1_poke(void);
#  You can use this function to write to video memory.
# 
#  Interface: Register-based arguments (not C-style)
#     Inputs: %cl  - The byte you wish to write
#             %eax - Offset from the start of video memory that you wish
#                    to write to
#    Outputs: Text-mode video screen is written to at location %eax with
#             the byte in %cl
#  Registers: Clobbers EDX

mp1_poke:
        movl    vmem_base_addr(,1),%edx
        movb    %cl,(%edx,%eax,1)
        ret

#    ----------------- Exported functions ---------------------

#  void mp1_rtc_tasklet(unsigned long garbage);
#  Performs three tasks:
# 	(1) updates the list of missiles (implement this in update_missiles,
#            below, and call it from here).
# 	(2) Redraw the bases - they may have been overwritten with missiles
# 	(3) Redraw the crosshairs - it may have been overwritten with missiles
#  Inputs   : none
#  Outputs  : none
#  Registers: Standard C calling convention

.globl mp1_rtc_tasklet
mp1_rtc_tasklet:

    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi


    pushl %eax
    pushl %ecx # caller save setup
    pushl %edx

    call update_missiles # call update missle, step 1 of tasklet
    popl %edx
    popl %ecx # caller save teaardown
    popl %eax

    #  go to part 2, the bases
    pushl %eax
    pushl %ecx # caller save setup
    pushl %edx
    call cities # call draw cities, step 2 of tasklet
    popl %edx
    popl %ecx # caller save teaardown
    popl %eax


    #  part 3 crosshairs
    pushl %eax
    pushl %ecx # caller save setup
    pushl %edx 
    call draw_xhair # call draw crosshair, step 3 of tasklet
    popl %edx
    popl %ecx # caller save teaardown
    popl %eax
    #  stack teardown
    popl %edi
    popl %esi
    popl %ebx
    leave
    ret


#  int mp1_ioctl(unsigned long arg, unsigned int cmd)
#  The dispatch function for the MP1 ioctls - should use the cmd argument
#  and a jumptable to execute one of the specific ioctls implemented below.
#  Inputs   : unsigned long arg - parameter to the mp1_ioctl_....
#           : unsigned int cmd  - specifies which mp1_ioctl_... function 
#           :                     to execute
#  Outputs  : Returns an integer - depends on which ioctl() function is called
#  Registers: Standard C calling convention

.globl mp1_ioctl
mp1_ioctl:
    movl 8(%esp), %ecx #  reads the value from kernal into ecx , Y = 8
    cmpl $4, %ecx # X = 4
    #  validity over 4
    ja inval
    # go to the jump table
    jmp *jumptable(, %ecx, 4)

    inval:
    movl $-1, %eax #  return -1 per instruction
    ret

jumptable:
    .long mp1_ioctl_startgame, mp1_ioctl_addmissile, mp1_ioctl_movexhairs, mp1_ioctl_getstatus, mp1_ioctl_endgame

#  ----------------- Functions private to this file -------------------
#  void update_missiles();
#  Performs one task:
# 	(1) updates the list of missiles 
#  Inputs   : none
#  Outputs  : none
#  Registers: Standard C calling convention
update_missiles:
    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx 
    pushl %esi
    pushl %edi
    movl mp1_missile_list, %edi #  storing missle in edi 
    xorl %ebx, %ebx #  previous pointer is 0

    linkedlist_loop: # loop for missile linked list
    cmpl $0, %edi #  NULL check
    je cleanagauserin #  no more missles, NULL, go city

    pushl %edi # save the value

    #  remove old missle visual
    movl 4(%edi), %esi #  bring it back for screen esi
    movl 8(%edi), %edi #  bring it back for screen edi
    shrl $16, %esi #  upper bits for x 16
    shrl $16, %edi #  upper bits for y , 16
    #  DRAW WITH POKE
    imull $2, %esi, %esi #  do 2*x
    movl %edi, %eax #  bring y into eax
    imull $160, %eax, %eax #  160 * y
    #  2*x + 160*y
    addl %esi, %eax #  make a total for eax
    movb $32, %cl #  space
    pushl %edx
    call mp1_poke #  poke with the proper arguments
    popl %edx

    popl %edi # remove from stack

    movl EXPLODED(%edi), %edx #  load explode
    cmpl $0, %edx #  check exploded == 0
    jne exploding

    #  je missle_notexploding #  documentation says to make missle continue  moving
    #  go explode, != 0
    #  pushl %edi #  push address of missle
    #  pushl %ebx #  push arg 2
    #  call go_explode
    #  popl %ebx #  pop
    #  popl %edi #  convention
    #  jmp cleanagauserin

missle_notexploding:
    movl VX(%edi), %edx #  Edx = VX
    movl VY(%edi), %ecx #  ECX = VY
    

    #  add velocity vectors
    addl %edx, X(%edi) #  update the x value in the struct
    addl %ecx, Y(%edi) #  update the y value in the struct
    movl 4(%edi), %edx #  bring it back for screen ebx
    movl 8(%edi), %ecx #  bring it back for screen ecx
    shrl $16, %edx #  upper bits for x
    shrl $16, %ecx #  upper bits for y

    cmpl $0, %edx #  see if x is less than 0
    jl caller_to_delete #  delete if negative
    cmpl $79, %edx #  79 check
    jg caller_to_delete #  delete if too much x
    cmpl $0, %ecx #  see if y is less than 0
    jl caller_to_delete #  delete if negative
    cmpl $24, %ecx #  24 check
    jg caller_to_delete #  delete if too much y
    jmp no_delete_here #  meets bounds

caller_to_delete:
    movl NEXT(%edi), %eax #  store next
    pushl %eax
    pushl %ecx # save all registers before delete label
    pushl %edx
    pushl %ebx 
    pushl %esi
    pushl %edi


    movl %ebx, %esi # bring in previous
    movl %edi, %edi # bring in current
    #  need to see where we are deleting the head
    movl NEXT(%edi), %ebx #  store next
    cmpl $0, %esi # front of list
    je delete_front1
    cmpl $0, %ebx # end of list
    je endof_list1
    movl %ebx, NEXT(%esi) #  next of previous to next
    jmp delete_curr #  delete the adjusted curr
delete_front1: #  special case in the front
    movl %ebx, mp1_missile_list #  change global head value
    jmp delete_curr1 # delete and free
endof_list1:
    movl $0, NEXT(%esi)
delete_curr1:
    pushl %eax
    pushl %ecx # caller save registers
    pushl %edx

    pushl %edi #  push the curr for free
    call mp1_free # free the node
    addl $4, %esp # clear the stack X = 4

    popl %edx
    popl %ecx # pop caller save registers
    popl %eax
    #  clear
    #  pop the rest

    popl %edi
    popl %esi
    popl %ebx
    popl %edx # pop all saved registers
    popl %ecx
    popl %eax
    
    movl %eax, %edi #  update edi to go to next

    jmp singlecycledonedelete #  go to next node ,increment already done

no_delete_here:
    movl DEST_X(%edi), %esi #  esi = destx 
    movl DEST_Y(%edi), %eax #  eax = desty
    cmpl %edx, %esi #  test for destx
    jne missle_alive #  dont explode missle
    cmpl %ecx, %eax #  test for desty
    jne missle_alive # dont explode, no x or y match
    # do explode
exploding:
    pushl %eax
    pushl %ecx # caller save registers
    pushl %edx

    pushl %edi #  pass in missile address
    call missile_explode # given function
    addl $4, %esp # clear stack X = 4
    cmpl $0, %eax #  missle_explode return address
    je skip_notify #  if zero do nothing
    popl %edx
    popl %ecx # teardown the caller save
    popl %eax

    pushl %eax
    pushl %ecx # caller save registers
    pushl %edx
    call mp1_notify_user #  Notify user-space program
    popl %edx
    popl %ecx # teardown caller save registers
    popl %eax
    jmp go_explode

skip_notify:
    popl %edx
    popl %ecx # other route, make sure stack is balanced
    popl %eax
    # pushl %edi #  push address of missile
    # pushl %ebx #  push arg 2
    # call go_explode #  explode at desetination
    # addl $8, %esp
    # movl %edx, %edi #  bring back the value

go_explode: # explosion fnction

    #  create stack
    #  callee save appropriate registers
    pushl %ebx 
    pushl %esi

    #  push the rest
    pushl %eax
    pushl %ecx # caller save registers
    pushl %edx

    # movl EXPLODED(%edi), %edx #  load explode
    # cmpl $0, %edx #  check if exploded is 0
    # jne draw_explosion
    movl EXPLODED(%edi), %edx #  load explode
    addl $-1, %edx #  subtract one from explode
      movl %edx, EXPLODED(%edi) #  opposite of load explode
      cmpl $0, %edx #  check if exploded is 0, explosion over for je
      jne draw_explosion #  dont delete missle
    # explosion over
    pushl %edi # preserve values
    pushl %esi 
    movl 4(%edi), %esi #  bring it back for screen esi
    movl 8(%edi), %edi #  bring it back for screen edi
    shrl $16, %esi #  upper bits for x
    shrl $16, %edi #  upper bits for y
    #  DRAW WITH POKE
    imull $2, %esi, %esi #  do 2*x
    movl %edi, %eax #  bring y into eax
    imull $160, %eax, %eax #  160 * y
    #  2*x + 160*y
    addl %esi, %eax #  make a total for eax
    movb $32, %cl #  space
    pushl %edx 
    call mp1_poke #  poke with the proper arguments
    popl %edx # edx changes, keep it
    popl %esi # pop the values
    popl %edi


    movl NEXT(%edi), %eax #  save next of edi to eax temp
    # start of delete label
    pushl %eax
    pushl %ecx
    pushl %edx

    #  create stack
    #  callee save appropriate registers
    pushl %ebx 
    pushl %esi
    pushl %edi


    movl %ebx, %esi # previous pointer
    movl %edi, %edi # current pointer
    #  need to see where we are deleting the head
    movl NEXT(%edi), %ebx #  store next
    cmpl $0, %esi # front of list
    je delete_front
    cmpl $0, %ebx # end of list
    je endof_list
    movl %ebx, NEXT(%esi) #  next of previous to next
    jmp delete_curr #  delete the adjusted curr
delete_front: #  special case in the front
    movl %ebx, mp1_missile_list #  change global head value
    jmp delete_curr # delete and free
endof_list:
    movl $0, NEXT(%esi)
delete_curr:
    pushl %eax
    pushl %ecx # caller save registers
    pushl %edx

    pushl %edi #  push the curr for free
    call mp1_free # free the node
    addl $4, %esp # clear the stack X = 4

    popl %edx
    popl %ecx # pop caller save registers
    popl %eax
    #  clear
    #  pop the rest
    popl %edi
    popl %esi
    popl %ebx

    popl %edx
    popl %ecx
    popl %eax

    movl %eax, %edi #  bring back the value


    # pop the first 5 registers
    popl %edx
    popl %ecx
    popl %eax # pop everything
    popl %esi
    popl %ebx

    jmp singlecycledonedelete #  go to next node ,increment already done


draw_explosion: #  draw explosion
    pushl %edi
    pushl %esi 
    movl 4(%edi), %esi #  bring it back for screen esi
    movl 8(%edi), %edi #  bring it back for screen edi
    shrl $16, %esi #  upper bits for x
    shrl $16, %edi #  upper bits for y
    #  DRAW WITH POKE
    imull $2, %esi, %esi #  do 2*x
    movl %edi, %eax #  bring y into eax
    imull $160, %eax, %eax #  160 * y
    #  2*x + 160*y
    addl %esi, %eax #  make a total for eax
    movb $64, %cl #  @
    pushl %edx 
    call mp1_poke #  poke with the proper arguments
    popl %edx

    popl %esi
    popl %edi

cleanupagain01:
    # movl %edi, %edx #  bring back the value
    #  clear FOR MISSLE EXPLODE
    #  pop the rest
    popl %edx
    popl %ecx # caller save registers
    popl %eax

    popl %esi # make sure esi and ebx arent changing
    popl %ebx
    #  tear down

    jmp singlecycledone # go to next node



missle_alive:
    pushl %edi
    movl 4(%edi), %esi #  bring it back for screen esi
    movl 8(%edi), %edi #  bring it back for screen edi
    shrl $16, %esi #  upper bits for x
    shrl $16, %edi #  upper bits for y

    #  DRAW WITH POKE
    imull $2, %esi, %esi #  do 2*x
    movl %edi, %eax #  bring y into eax
    imull $160, %eax, %eax #  160 * y
    #  2*x + 160*y
    popl %edi
    addl %esi, %eax #  make a total for eax
    pushl %ecx # preserve ecx value
    xorl %ecx, %ecx
    movb C(%edi), %cl #  new char
    pushl %edx 
    call mp1_poke #  poke  with the proper arguments
    popl %edx
    popl %ecx
    jmp singlecycledone # go to next node

singlecycledone:
        #  go to next missle
        movl %edi, %ebx #  store the previous pointer for remove
        movl NEXT(%edi), %edi #  update address for edi, the linked list stored earlier

        jmp linkedlist_loop # go to loop

singlecycledonedelete:
# already moved to next
        jmp linkedlist_loop

cleanagauserin: #  UPDATE MISSLE PART
    #  clear
    popl %edi
    popl %esi
    popl %ebx
    #  tear down stack frame
    leave
    ret


#  int mp1 ioctl startgame (unsigned long ignore);
# 	starts the game
# Inputs   : unsigned long arg - parameter to ignore
# 		  
#  Registers: Standard C calling convention

mp1_ioctl_startgame:
    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi
    #  ignore parameter
    #  mp1_missile_list = NULL;
    movl $0, mp1_missile_list
    movl $0x00FFFFFF, base_alive #  little endian
    movl $0, mp1_score #  score is 0


    #  go to 40,12
    movl $40, crosshairs_x
    movl $12, crosshairs_y

    popl %edi
    popl %esi
    popl %ebx
    #  tear down stack frame
    leave
    ret


# int mp1 ioctl addmissile (struct missile* user missile);
#  Adds the missile based on the pointer to the struct that's passed in
# Inputs   : struct missile* user missile - parameter to point to the new missile
# 		  
#  Registers: Standard C calling convention
mp1_ioctl_addmissile:
    #  frame setup, create stack
    pushl %ebp
    movl %esp, %ebp
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi

    #  do a malloc for the new missle

    pushl %eax
    pushl %ecx
    pushl %edx # caller save registers

    pushl $33
    #  size of struct with padding
    call mp1_malloc
    addl $4, %esp #  move stack pointer for a long, X= 4
    movl %eax, %esi #  pointer for malloc in eax needs to move to esi
    #  allocation fail check
    popl %edx
    popl %ecx # pop caller save registers
    popl %eax
    cmpl $0, %esi 
    je noaddress #  allocation fail return -1 per documentation

    #  copy from user to kernal
    movl 8(%ebp), %edi #  when you store 2 variables of 4 bytes, move base pointer 

    pushl %ecx # push caller save registers
    pushl %edx
    pushl $33 #  struct is 33 bytes
    pushl %edi #  source for call
    pushl %esi #  destination for call
    call mp1_copy_from_user #  user has the missle struct
    addl $12, %esp #  pushed 3 things in stack, need to clear, 3 of 4 = 12
    popl %edx
    popl %ecx # pop caller save registers
    cmpl $0, %eax #  check for copy fail
    jne nocopy #  successful copy returns 0, we want the fail

    #  last part, add missle to linked list
    movl mp1_missile_list, %eax
    #  Load the previous into eax as general practice
    movl %eax, NEXT(%esi)
    #  %esi has the old address from earlier, changes the  next
    movl %esi, mp1_missile_list
    #  update head

    #  teardown registers
    popl %edi
    popl %esi
    popl %ebx

    xorl %eax, %eax #  zero eax for success if reaches there
    leave
    ret

#  failed to allocate
noaddress:
    #  teardown registers
    popl %edi
    popl %esi
    popl %ebx
    movl $-1, %eax
    #  return value -1, eax
    leave
    ret

#  could not copy from user
nocopy:	
    pushl %eax
    pushl %ecx # push caller save registers
    pushl %edx

    pushl %esi #  free what mp1 malloc created for esi the destination
    call mp1_free #  free allocated memory
    addl $4, %esp #  clean arg, 4 bytes
    #  teardown registers
    popl %edx # pop caller save registers
    popl %ecx
    popl %eax

    popl %edi
    popl %esi
    popl %ebx
    movl $-1, %eax
    #  return value -1, eax
    leave
    ret

# int mp1 ioctl movexhairs (unsigned long xhair delta packed);
# moves the crosshair based on the deltas calcualted from the packed parameter
# Inputs   : unsigned long xhair delta packed - parameter that includes the deltas for x and y
# 		  
#  Registers: Standard C calling convention
mp1_ioctl_movexhairs:

    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi
    movl 8(%ebp), %edi
    #  bringing in the paramteter for the coordinates
    #  clear cross hair

    movl crosshairs_x, %ecx #  bring x in
    imull $2, %ecx, %ecx #  do 2*x ecx = 2x
    movl crosshairs_y, %eax #  bring y in
    imull $160, %eax, %eax #  160 * y
    #  2*x + 160*y
    addl %ecx, %eax #  make a total for eax
    movb $32, %cl #  space 
    pushl %edx
    call mp1_poke #  poke with the proper arguments
    popl %edx #  poke scrambles edx
    #  teardown registers


    movl %edi, %ebx
    #  for the y parameter
    sarl $16, %edi #  edi now has y
    movswl %bx, %ebx #  ebx has X 00000000 11111111
    
    xorl %ecx, %ecx #  clearing register for x
    xorl %edx, %edx #  clearing register for y
    #  Load x and y
    movl crosshairs_y, %edx
    movl crosshairs_x, %ecx
    #  Add vals
    addl %edi, %edx #  new y
    addl %ebx, %ecx #  new x

    #  check min_x
    cmpl $0, %ecx
    jl adjustmin_x
    jmp checkmax_x

adjustmin_x:
    #  adjust minimum X
    movl $0, %ecx

checkmax_x:
    #  Check max x
    cmpl $79, %ecx
    jg adjustmax_x
    jmp checkmin_y

adjustmax_x:
    #  adjust for maximum x
    movl $79, %ecx

checkmin_y:
    #  Check minimum y
    cmpl $0, %edx
    jl adjustmin_y
    jmp checkmax_y

adjustmin_y:
    #  adjust for min y
    movl $0, %edx

checkmax_y:
    #  Check max y
    cmpl $24, %edx
    jg adjustmax_y
    jmp add_delta_coord

adjustmax_y:
    #  adjust for max y
    movl $24, %edx

add_delta_coord:
    #  Update global
    movl %edx, crosshairs_y
    movl %ecx, crosshairs_x
    #  draws cross hairs at those values 
    pushl %eax
    pushl %ecx #  caller save
    pushl %edx
    call draw_xhair
    #  clear register for teardown
    popl %edx
    popl %ecx #  teardown
    popl %eax

    movl $0, %eax #  success
    popl %edi
    popl %esi
    popl %ebx #  teardown
    leave
    ret

#  void draw_xhair();
#  Performs one task:
# 	(1) draws the crosshair at the right coordinate
#  Inputs   : none
#  Outputs  : none
#  Registers: Standard C calling convention

draw_xhair:
    #  call function buildup
    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx #  to store x
    pushl %esi
    pushl %edi

    #  DRAW WITH POKE
    xorl %ecx, %ecx #  clear ecx
    movl crosshairs_x, %ecx #  bring x in
    imull $2, %ecx, %ecx #  do 2*x
    movl crosshairs_y, %eax #  bring y in
    imull $160, %eax, %eax #  160 * y
    #  2*x + 160*y
    addl %ecx, %eax #  make a total for eax
    xorl %ecx, %ecx
    movb $43, %cl #  crosshair
    pushl %edx 
    call mp1_poke #  poke with the proper arguments
    popl %edx
    #  teardown registers
    popl %edi
    popl %esi
    popl %ebx
    leave
    ret


# int mp1 ioctl getstatus (unsigned long* user status);
# gets the status of the game by checking the values at bits 16 17 18
# Inputs   : unsigned long* user status - put in the score into the right bits of the parameter and then the status of the bases
# 		  
#  Registers: Standard C calling convention
mp1_ioctl_getstatus:
    #  frame setup, create stack
    pushl %ebp
    movl %esp, %ebp
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi

    # clear the temps
    xorl %ebx, %ebx
    xorl %edi, %edi #  3 bit store
    xorl %edx, %edx

    #  clear the registers
    movl base_alive, %ebx #  ebx for base alive
    movl %ebx, %esi 
    andl $0x000000FF, %esi #  and vase alive with mask

    cmpl $0, %esi #  check for dead or alive
    je destroyed_1 #   dead
    addl $1, %edi #  add 1 if alive (==1)
destroyed_1:
    #  go to second
    shll $1, %edi #  shift left
    movl %ebx, %esi 
    andl $0x0000FF00, %esi #  and vase alive with mask
    cmpl $0, %esi #  check for dead or alive
    je destroyed_2 #   dead
    addl $1, %edi #  add one if alive
destroyed_2:
    #  check for third 
    shll $1, %edi #  shift left
    movl %ebx, %esi 
    andl $0x00FF0000, %esi #  and vase alive with mask
    cmpl $0, %esi #  check for dead or alive
    je destroyed_3 #   dead
    addl $1, %edi #  add one if alive
destroyed_3:
    #  shift for 16.17.18 
    shll $16, %edi
    movl mp1_score, %edx
    movw %dx, %di
    #  loading the pointer into esi
    movl 8(%ebp), %esi
    #  load 16 bit score to ebx
    #  user space kernel documentation thing
    pushl %edi 
    movl %esp, %eax # gets from address
    pushl %ecx #  TA casual
    pushl %edx
    pushl $4 #  4 bytes
    pushl %eax #  push val
    pushl %esi #  destination
    call mp1_copy_to_user
    addl $12, %esp #  manual teardown to stack, 4 4 4 
    popl %edx
    popl %ecx
    popl %edi #  remove push
    xorl %edx, %edx #  clear edx
    cmpl $0, %eax #  check for a non zero return value post copy to usser
    jne itfailed_one #  return -1
    #  teardown registers
    popl %edi
    popl %esi
    popl %ebx
    xorl %eax, %eax #  zero eax for success if reaches there
    leave
    ret
itfailed_one:
    #  the popping
    popl %edi
    popl %esi
    popl %ebx
    
    #  the negative 1
    movl $-1, %eax #  return -1
    leave
    ret


# int mp1 ioctl endgame (unsigned long ignore);
# ends the game and does all the clean up and free stuff
# Inputs   : unsigned long ignore - parameter to ignore
# 		  
#  Registers: Standard C calling convention
mp1_ioctl_endgame:

    #  frame setup, create stack
    pushl %ebp
    movl %esp, %ebp
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi

    #  retrieve the parameter from the stack
    movl 8(%ebp), %ebx
    movl mp1_missile_list, %edi #  node* temp = head
    clean_loop:
        #  check if edi null
        cmpl $0, %edi
        je break_loop
        movl NEXT(%edi), %esi

        #  caller save the registers before calling mp1_free on %edi
        pushl %eax
        pushl %ecx
        pushl %edx
        pushl %edi
        call mp1_free #  mp1_free(temp)
        addl $4, %esp #  caller teardown, x = 4
        popl %edx
        popl %ecx
        popl %eax

        movl %esi, %edi #  edi is now pointing to the next node from the clear one
        jmp clean_loop
    break_loop:
    #  stack teardown
        movl $0, mp1_missile_list  #  set list head to NULL
        popl %edi
        popl %esi
        popl %ebx
        leave
        ret


#  void cities();
#  Performs one task:
# 	(1) draws the cities at the right location and handles base dead
# Inputs  : none     Outputs: none
#  Registers: Standard C calling convention
cities:
    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx #  to store x
    pushl %esi
    pushl %edi

    #  logic for first city
    movl base_alive, %edi
    andl $1, %edi #  logic for city 1
    andl $0x000000FF, %edi #  first city
    movl $18, %ebx #  x coord for city 1 start
    cmpl $0, %edi #  check if it's 1 or 0
    je onedead
    jmp onealive

onealive:
    pushl %eax
    pushl %ecx # pushing caller save registers
    pushl %edx
    pushl %ebx #  pushing my x value
    call drawalive
    addl $4, %esp
    popl %edx
    popl %ecx # popping caller save registers
    popl %eax
    #  draw a base at ebx,esi ^
    jmp citytwo_test

onedead:
    pushl %eax
    pushl %ecx # pushing caller save registers
    pushl %edx
    pushl %ebx #  pushing my x value
    call drawdead
    addl $4, %esp
    popl %edx
    popl %ecx # popping caller save registers
    popl %eax
    #  draw a broken base at ebx,esi ^
    jmp citytwo_test

citytwo_test:
    #  logic for second 
    movl base_alive, %edi #  edi reset
    andl $0x0000FF00, %edi #  second city
    movl $38, %ebx #  start X
    cmpl $0, %edi #  check if it's 1 or 0
    je twodead
    jmp twoalive

twoalive:
    
    pushl %eax
    pushl %ecx
    pushl %edx # pushing caller save registers
    pushl %ebx #  pushing my x value
    call drawalive
    addl $X, %esp
    popl %edx
    popl %ecx # popping caller save registers
    popl %eax
    #  draw a base at ebx,esi ^
    jmp citythree_test

twodead:
    pushl %eax
    pushl %ecx # pushing caller save registers
    pushl %edx
    pushl %ebx #  pushing my x value
    call drawdead
    addl $4, %esp
    popl %edx
    popl %ecx # popping caller save registers
    popl %eax
    #  draw a broken base at ebx,esi ^
    jmp citythree_test

citythree_test:
    #  logic for three
    movl base_alive, %edi #  edi reset
    andl $0x00FF0000, %edi #  third city
    movl $58, %ebx #  start X
    cmpl $0, %edi #  check if it's 1 or 0
    je threedead
    jmp threealive

threealive:
    #  alive city print
    pushl %eax
    pushl %ecx # pushing caller save registers
    pushl %edx
    pushl %ebx #  pushing my x value
    call drawalive
    addl $4, %esp
    popl %edx
    popl %ecx # popping caller save registers
    popl %eax
    #  draw a base at ebx,esi ^
    jmp cleanup

threedead:
    pushl %eax
    pushl %ecx # pushing caller save registers
    pushl %edx
    pushl %ebx #  pushing my x value
    call drawdead
    addl $4, %esp
    popl %edx
    popl %ecx
    popl %eax # popping caller save registers
    #  draw a broken base at ebx,esi ^
    jmp cleanup

cleanup:
    #  clear
    popl %edi
    popl %esi
    popl %ebx
    #  tear down stack frame
    leave
    ret

drawalive:
    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi

    movl $0, %edi #  edi for counter
    leal base_pic, %esi #  address of start of alive base
    movl 8(%ebp), %eax #  grabs the passed in value to eax, x coord
    #  2*x + 160*y
    imull $2, %eax #  eax has adjusted x coord
    movl $160, %ebx #  move the value for 160 to ebx
    imull $24, %ebx #  ebx has the y adjust
    addl %ebx, %eax #  add x to y adjust, store in x adjust eax

alive_looper:
    cmpl $5, %edi #  loop 5 times
    je stoploop #  break loop
    movb (%esi, %edi), %cl #  get address of adjusted char and print
    pushl %edx
    call mp1_poke #  go to screen
    popl %edx
    addl $2, %eax #  move counter by 2 because 2*x, width is 2 
    addl $1, %edi #  move esi up
    jmp alive_looper #  go again
stoploop:
    popl %edi
    popl %esi
    popl %ebx
    #  tear down stack frame
    leave
    ret

drawdead:
    pushl %ebp
    movl %esp, %ebp
    #  create stack
    #  callee save appropriate registers
    pushl %ebx
    pushl %esi
    pushl %edi

    movl $0, %edi #  edi for counter
    leal dead_base_pic, %esi #  address of start of alive base
    movl 8(%ebp), %eax #  grabs the passed in value to eax, x coord
    #  2*x + 160*y
    imull $2, %eax #  eax has adjusted x coord
    movl $160, %ebx #  move the value for 160 to ebx
    imull $24, %ebx #  ebx has the y adjust
    addl %ebx, %eax #  add x to y adjust, store in x adjust eax

dead_looper:
    cmpl $5, %edi #  loop times
    je stoploopdead #  break loop
    movb (%esi, %edi), %cl #  get address of adjusted char and print
    pushl %edx
    call mp1_poke #  go to screen
    popl %edx
    addl $2, %eax #  move counter by 2 because 2*x, width is 2 
    addl $1, %edi #  move esi up
    jmp dead_looper #  go again
stoploopdead:
    popl %edi
    popl %esi
    popl %ebx
    #  tear down stack frame
    leave
    ret
